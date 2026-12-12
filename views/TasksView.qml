import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import ".." as Plugin
import "../Model.js" as Model

// Working area of the tasks tab: header, search, the add form and both lists.
Item {
  id: root

  property var strings
  property string searchText: ""
  property int cursorIndex: -1
  property var deleteTarget: null
  property var tagTarget: null
  property string taskError: ""
  property string pickerTagId: ""
  property bool pickerTouched: false
  property string trackedTag: ""

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(textColor, 0.62)
  readonly property color faintColor: Util.alpha(textColor, 0.38)
  readonly property color borderColor: Util.alpha(textColor, 0.12)
  readonly property color cardColor: Util.alpha(textColor, 0.045)
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent

  readonly property var activeList: Model.activeTasks(Plugin.Store.data, Plugin.Store.ui.selectedTagId, root.searchText)
  readonly property var doneList: Model.completedTasks(Plugin.Store.data, Plugin.Store.ui.selectedTagId, root.searchText)

  readonly property var pickerOptions: {
    var list = [{ label: root.strings.t("tasks.pickerNone"), value: "" }]
    var tags = Plugin.Store.data.tags || []
    for (var i = 0; i < tags.length; i++) list.push({ label: "#" + tags[i].name, value: tags[i].id })
    return list
  }

  function inheritedTagId() {
    var id = Plugin.Store.ui.selectedTagId
    if (id === Model.FILTER_ALL || id === Model.FILTER_UNTAGGED) return ""
    return Model.findTag(Plugin.Store.data, id) ? id : ""
  }

  readonly property string chosenTagId: pickerTouched ? pickerTagId : inheritedTagId()

  function inkOn(color) {
    var l = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
    var bg = Commons.Color.popups.background
    var fg = Commons.Color.popups.text
    var lb = 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b
    var lf = 0.2126 * fg.r + 0.7152 * fg.g + 0.0722 * fg.b
    return Math.abs(l - lb) > Math.abs(l - lf) ? bg : fg
  }

  function toggleTaskTag(tagId) {
    if (!root.tagTarget) return
    var task = Model.findTask(Plugin.Store.data, root.tagTarget.id)
    if (!task) return
    var ids = []
    var found = false
    for (var i = 0; i < task.tagIds.length; i++) {
      if (task.tagIds[i] === tagId) found = true
      else ids.push(task.tagIds[i])
    }
    if (!found) ids.push(tagId)
    Plugin.Store.updateTask(task.id, { tagIds: ids })
  }

  function filterName() {
    if (Plugin.Store.ui.selectedTagId === Model.FILTER_ALL) return root.strings.t("filters.all")
    if (Plugin.Store.ui.selectedTagId === Model.FILTER_UNTAGGED) return root.strings.t("filters.untagged")
    var tag = Model.findTag(Plugin.Store.data, Plugin.Store.ui.selectedTagId)
    return tag ? "#" + tag.name : root.strings.t("filters.all")
  }

  function tagNames(task) {
    var out = []
    for (var i = 0; i < task.tagIds.length; i++) {
      var tag = Model.findTag(Plugin.Store.data, task.tagIds[i])
      if (tag) out.push(tag.name)
    }
    return out
  }

  function reportError(code) {
    root.taskError = code === "" ? "" : root.strings.t("errors." + code)
    if (code !== "") errorTimer.restart()
  }

  function submitTask() {
    if (Plugin.Store.readOnly) return
    var selected = root.chosenTagId
    var code = Plugin.Store.addTask(taskInput.text, selected)
    if (code === "") {
      taskInput.text = ""
      root.taskError = ""
      root.cursorIndex = -1
      taskInput.forceActiveFocus()
    } else {
      root.reportError(code)
    }
  }

  function moveCursor(delta) {
    if (root.activeList.length === 0) return
    var next = root.cursorIndex + delta
    if (next < 0) next = 0
    if (next >= root.activeList.length) next = root.activeList.length - 1
    root.cursorIndex = next
    var row = Style.space(60) + Style.space(6)
    var y = next * row
    if (y < scroller.contentY) scroller.contentY = y
    else if (y + Style.space(60) > scroller.contentY + scroller.height)
      scroller.contentY = y + Style.space(60) - scroller.height
    scroller.forceActiveFocus()
  }

  Component.onCompleted: root.trackedTag = Plugin.Store.ui.selectedTagId

  Connections {
    target: Plugin.Store
    function onUiChanged() {
      var id = Plugin.Store.ui.selectedTagId
      if (id === root.trackedTag) return
      root.trackedTag = id
      root.pickerTouched = false
    }
  }

  function focusAdd() {
    taskInput.forceActiveFocus()
  }

  function focusList() {
    scroller.forceActiveFocus()
  }

  Timer {
    id: errorTimer
    interval: 4000
    onTriggered: root.taskError = ""
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(8)

    // ---- header -------------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      Layout.topMargin: Style.space(2)
      spacing: Style.space(8)

      Text {
        Layout.fillWidth: true
        text: root.filterName()
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: root.textColor
        font.family: Style.font.family
        font.pixelSize: Style.font.heading
        font.bold: true
      }

      Text {
        text: root.strings.tn("tasks.count", root.activeList.length).arg(Commons.I18n.formatNumber(root.activeList.length))
        textFormat: Text.PlainText
        color: root.dimColor
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      Item {
        Layout.preferredWidth: Style.space(240)
        Layout.preferredHeight: searchField.implicitHeight

        TextField {
          id: searchField
          anchors.fill: parent
          horizontalPadding: Style.space(28)
          placeholderText: root.strings.t("tasks.searchPlaceholder")
          foreground: root.textColor
          accent: root.accentColor
          onTextChanged: {
            root.searchText = text
            root.cursorIndex = -1
          }
          Keys.onEscapePressed: function(event) {
            text = ""
            event.accepted = true
          }
        }

        Text {
          anchors.left: parent.left
          anchors.leftMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          text: "\uf002"
          textFormat: Text.PlainText
          color: root.dimColor
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }

    // ---- add form -----------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(6)

      Item {
        Layout.fillWidth: true
        Layout.preferredHeight: taskInput.implicitHeight

        TextField {
          id: taskInput
          anchors.fill: parent
          horizontalPadding: Style.space(28)
          placeholderText: root.strings.t("tasks.addPlaceholder")
          foreground: root.textColor
          accent: root.accentColor
          enabled: !Plugin.Store.readOnly
          onAccepted: root.submitTask()
          Keys.onEscapePressed: function(event) {
            text = ""
            event.accepted = true
          }
        }

        Text {
          anchors.left: parent.left
          anchors.leftMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          text: "󰐕"
          textFormat: Text.PlainText
          color: root.accentColor
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      Dropdown {
        Layout.preferredWidth: Style.space(150)
        Layout.preferredHeight: taskInput.implicitHeight
        rowHeight: taskInput.implicitHeight
        showLabel: false
        value: root.chosenTagId
        options: root.pickerOptions
        foreground: root.textColor
        accent: root.accentColor
        onChanged: function(value) {
          root.pickerTouched = true
          root.pickerTagId = value
        }
      }

      Rectangle {
        Layout.preferredWidth: addLabel.implicitWidth + Style.space(28)
        Layout.preferredHeight: taskInput.implicitHeight
        radius: Style.cornerRadius
        enabled: !Plugin.Store.readOnly
        opacity: enabled ? 1 : 0.45
        color: addHover.hovered ? Qt.lighter(root.accentColor, 1.12) : root.accentColor

        HoverHandler { id: addHover }

        Text {
          id: addLabel
          anchors.centerIn: parent
          text: root.strings.t("tasks.add")
          textFormat: Text.PlainText
          color: root.inkOn(root.accentColor)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        MouseArea {
          anchors.fill: parent
          enabled: parent.enabled
          cursorShape: Qt.PointingHandCursor
          onClicked: root.submitTask()
        }
      }
    }

    Text {
      Layout.fillWidth: true
      visible: root.taskError !== ""
      text: root.taskError
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      color: root.urgentColor
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }

    // One scroller: a short list leaves the completed section on the bottom
    // edge, a long list scrolls as a whole so the two sections never overlap.
    Flickable {
      id: scroller
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      contentWidth: width
      contentHeight: Math.max(height, taskColumn.implicitHeight)
      boundsBehavior: Flickable.StopAtBounds
      focus: true

      Keys.onUpPressed: function(event) { root.moveCursor(-1); event.accepted = true }
      Keys.onDownPressed: function(event) { root.moveCursor(1); event.accepted = true }
      Keys.onReturnPressed: function(event) {
        if (root.cursorIndex >= 0 && root.cursorIndex < root.activeList.length)
          Plugin.Store.toggleTask(root.activeList[root.cursorIndex].id)
        event.accepted = true
      }
      Keys.onSpacePressed: function(event) {
        if (root.cursorIndex >= 0 && root.cursorIndex < root.activeList.length)
          Plugin.Store.toggleTask(root.activeList[root.cursorIndex].id)
        event.accepted = true
      }
      Keys.onDeletePressed: function(event) {
        if (root.cursorIndex >= 0 && root.cursorIndex < root.activeList.length)
          root.deleteTarget = root.activeList[root.cursorIndex]
        event.accepted = true
      }

      Column {
        id: taskColumn
        width: scroller.width
        spacing: Style.space(6)

        Text {
          id: emptyHint
          width: parent.width
          visible: root.activeList.length === 0
          height: visible ? implicitHeight : 0
          text: root.searchText !== "" ? root.strings.t("tasks.noMatches") : root.strings.t("tasks.empty")
          textFormat: Text.PlainText
          color: root.faintColor
          horizontalAlignment: Text.AlignHCenter
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: root.activeList

          delegate: TaskItem {
            required property var modelData
            required property int index
            width: taskColumn.width
            title: modelData.title
            badges: root.tagNames(modelData)
            selected: index === root.cursorIndex
            editTooltip: root.strings.t("tasks.edit")
            tagsTooltip: root.strings.t("tasks.editTags")
            deleteTooltip: root.strings.t("tasks.delete")
            onToggled: Plugin.Store.toggleTask(modelData.id)
            onTitleEdited: function(title) { Plugin.Store.updateTask(modelData.id, { title: title }) }
            onTagsRequested: root.tagTarget = modelData
            onDeleteRequested: root.deleteTarget = modelData
            onActivated: {
              root.cursorIndex = index
              scroller.forceActiveFocus()
            }
          }
        }

        Item {
          width: 1
          visible: root.doneList.length > 0
          height: {
            if (!visible) return 0
            var rows = root.activeList.length * (Style.space(60) + taskColumn.spacing)
            var hint = emptyHint.visible ? emptyHint.height + taskColumn.spacing : 0
            var done = completedBlock.implicitHeight + taskColumn.spacing
            return Math.max(0, scroller.height - rows - hint - done)
          }
        }

        Column {
          id: completedBlock
          width: taskColumn.width
          spacing: Style.space(6)
          visible: root.doneList.length > 0

          Item {
            width: parent.width
            height: Style.space(30)

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width - toggleRow.width - Style.space(12)
              height: 1
              color: root.borderColor
            }

            Row {
              id: toggleRow
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Plugin.Store.ui.showCompleted ? "\uf070" : "\uf06e"
                textFormat: Text.PlainText
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (Plugin.Store.ui.showCompleted
                  ? root.strings.t("tasks.hideCompleted")
                  : root.strings.t("tasks.showCompleted")).arg(Commons.I18n.formatNumber(root.doneList.length))
                textFormat: Text.PlainText
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }

            MouseArea {
              anchors.fill: toggleRow
              anchors.margins: -Style.space(4)
              cursorShape: Qt.PointingHandCursor
              onClicked: Plugin.Store.setUi({ showCompleted: !Plugin.Store.ui.showCompleted })
            }
          }

          Repeater {
            model: Plugin.Store.ui.showCompleted ? root.doneList : []

            delegate: TaskItem {
              required property var modelData
              width: taskColumn.width
              title: modelData.title
              badges: root.tagNames(modelData)
              completed: true
              editable: false
              tagsTooltip: root.strings.t("tasks.editTags")
              deleteTooltip: root.strings.t("tasks.delete")
              onToggled: Plugin.Store.toggleTask(modelData.id)
              onTagsRequested: root.tagTarget = modelData
              onDeleteRequested: root.deleteTarget = modelData
            }
          }
        }
      }
    }
  }

  Rectangle {
    id: tagEditor
    anchors.fill: parent
    z: 20
    visible: root.tagTarget !== null
    focus: visible
    color: Util.alpha(Commons.Color.popups.background, 0.94)
    border.width: Style.normalBorderWidth
    border.color: root.borderColor
    radius: Style.cornerRadius

    function taskHas(tagId) {
      if (!root.tagTarget) return false
      var task = Model.findTask(Plugin.Store.data, root.tagTarget.id)
      if (!task) return false
      for (var i = 0; i < task.tagIds.length; i++) if (task.tagIds[i] === tagId) return true
      return false
    }

    Column {
      anchors.fill: parent
      anchors.margins: Style.space(16)
      spacing: Style.space(8)

      RowLayout {
        width: parent.width

        Text {
          Layout.fillWidth: true
          text: root.strings.t("tasks.editTags")
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        PanelActionButton {
          iconText: "󰅖"
          foreground: root.dimColor
          tooltipText: root.strings.t("common.close")
          onClicked: root.tagTarget = null
        }
      }

      Text {
        width: parent.width
        visible: (Plugin.Store.data.tags || []).length === 0
        text: root.strings.t("tasks.noTags")
        textFormat: Text.PlainText
        color: root.faintColor
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      Flickable {
        width: parent.width
        height: Math.max(0, Math.min(tagList.implicitHeight, parent.height - Style.space(48)))
        contentHeight: tagList.implicitHeight
        clip: true
        visible: (Plugin.Store.data.tags || []).length > 0

        Column {
          id: tagList
          width: parent.width
          spacing: Style.space(4)

          Repeater {
            model: Plugin.Store.data.tags || []

            delegate: Rectangle {
              required property var modelData
              width: tagList.width
              height: Style.space(36)
              radius: Style.cornerRadius
              color: tagEditor.taskHas(modelData.id)
                ? Style.selectedFillFor(root.textColor, root.accentColor)
                : (tagRowHover.hovered ? Style.hoverFillFor(root.textColor, root.accentColor) : "transparent")

              HoverHandler { id: tagRowHover }

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: tagEditor.taskHas(modelData.id) ? "\uf14a" : "\uf0c8"
                textFormat: Text.PlainText
                color: tagEditor.taskHas(modelData.id) ? root.accentColor : root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(32)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: root.textColor
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleTaskTag(modelData.id)
              }
            }
          }
        }
      }
    }

    Keys.onEscapePressed: function(event) {
      root.tagTarget = null
      event.accepted = true
    }
  }

  ChoiceDialog {
    id: deleteConfirm
    anchors.fill: parent
    z: 20
    opened: root.deleteTarget !== null
    selectedIndex: 1
    message: root.strings.t("tasks.deleteConfirm")
    confirmText: root.strings.t("tasks.delete")
    cancelText: root.strings.t("common.cancel")
    foreground: root.textColor
    background: Commons.Color.popups.background
    fontFamily: Style.font.family
    onOpenedChanged: if (opened) forceActiveFocus()
    onCanceled: root.deleteTarget = null
    onConfirmed: {
      if (root.deleteTarget) Plugin.Store.deleteTask(root.deleteTarget.id)
      root.deleteTarget = null
    }
    Keys.onPressed: function(event) {
      handleKey(event)
      event.accepted = true
    }
  }
}
