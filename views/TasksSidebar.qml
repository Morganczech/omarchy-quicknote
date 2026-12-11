import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import ".." as Plugin
import "../Model.js" as Model

// Left column of the tasks view: the tag filters, then tag management.
Item {
  id: root

  property var strings

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(textColor, 0.62)
  readonly property color faintColor: Util.alpha(textColor, 0.38)
  readonly property color borderColor: Util.alpha(textColor, 0.12)
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent

  readonly property var counts: Plugin.Store.tagCounts
  readonly property var tags: Plugin.Store.data.tags || []

  property bool managing: false
  property string renamingId: ""
  property var deleteTarget: null
  property string error: ""
  property string newTagText: ""

  Timer {
    id: errorTimer
    interval: 4000
    onTriggered: root.error = ""
  }

  function tagRows() {
    var rows = [
      { id: Model.FILTER_ALL, label: strings.t("filters.all"), count: counts.all, managed: false, icon: "\uf03a" },
      { id: Model.FILTER_UNTAGGED, label: strings.t("filters.untagged"), count: counts.untagged, managed: false, icon: "\uf05e" }
    ]
    var list = tags
    for (var i = 0; i < list.length; i++) {
      rows.push({
        id: list[i].id,
        label: list[i].name,
        count: counts.byId[list[i].id] || 0,
        managed: true,
        icon: "\uf02b"
      })
    }
    return rows
  }

  function reportError(code) {
    if (!code) return
    root.error = strings.t("errors." + code)
    errorTimer.restart()
  }

  function submitNewTag() {
    var code = Plugin.Store.addTag(root.newTagText)
    if (code === "") {
      root.newTagText = ""
      root.error = ""
    } else {
      root.reportError(code)
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(8)

    RowLayout {
      Layout.fillWidth: true
      Layout.topMargin: Style.space(4)
      spacing: Style.space(6)

      Text {
        Layout.fillWidth: true
        text: strings.t("filters.title")
        textFormat: Text.PlainText
        color: root.faintColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.letterSpacing: 0.6
      }

      Text {
        text: Commons.I18n.formatNumber(root.tags.length)
        textFormat: Text.PlainText
        color: root.faintColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }

      PanelActionButton {
        iconText: "\uf013"
        size: Style.space(22)
        fontSize: Style.font.caption
        foreground: root.managing ? root.accentColor : root.faintColor
        tooltipText: strings.t("tags.manage")
        onClicked: {
          root.managing = !root.managing
          if (!root.managing) root.renamingId = ""
        }
      }
    }

    ListView {
      id: filterList
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      spacing: Style.space(2)
      model: root.tagRows()

      delegate: Item {
        required property var modelData
        width: filterList.width
        height: Style.space(32)

        readonly property bool current: Plugin.Store.ui.selectedTagId === modelData.id
        readonly property bool hot: hover.hovered || current

        Rectangle {
          anchors.fill: parent
          radius: Style.cornerRadius
          color: parent.current
            ? Style.selectedFillFor(root.textColor, root.accentColor)
            : (parent.hot ? Style.hoverFillFor(root.textColor, root.accentColor) : "transparent")
          border.width: parent.current ? Style.normalBorderWidth : 0
          border.color: Util.alpha(root.accentColor, 0.5)
        }

        HoverHandler { id: hover }

        Text {
          id: rowIcon
          anchors.left: parent.left
          anchors.leftMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          text: modelData.icon
          width: implicitWidth
          textFormat: Text.PlainText
          color: parent.current ? root.accentColor : root.dimColor
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Text {
          id: rowLabel
          anchors.left: rowIcon.right
          anchors.leftMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - rowIcon.width - countLabel.width - actionsRow.width - Style.space(40)
          text: modelData.label
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: parent.current ? root.accentColor : root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        TextField {
          id: renameField
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          visible: modelData.managed && root.renamingId === modelData.id
          height: Style.space(26)
          verticalPadding: Style.space(2)
          foreground: root.textColor
          accent: root.accentColor
          onAccepted: root.commitRename(modelData.id, text)
          onEditingFinished: if (visible) root.commitRename(modelData.id, text)
          Keys.onEscapePressed: function(event) {
            root.renamingId = ""
            event.accepted = true
          }
        }

        Row {
          id: actionsRow
          anchors.right: parent.right
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)
          visible: modelData.managed && root.managing && root.renamingId !== modelData.id

          PanelActionButton {
            iconText: "󰏫"
            size: Style.space(22)
            fontSize: Style.font.caption
            foreground: root.dimColor
            tooltipText: strings.t("tags.rename")
            onClicked: {
              root.renamingId = modelData.id
              Qt.callLater(function() {
                renameField.text = modelData.label
                renameField.forceActiveFocus()
                renameField.selectAll()
              })
            }
          }

          PanelActionButton {
            iconText: "󰆴"
            size: Style.space(22)
            fontSize: Style.font.caption
            foreground: Util.alpha(root.urgentColor, 0.9)
            tooltipText: strings.t("tags.delete")
            onClicked: root.deleteTarget = { id: modelData.id, name: modelData.label }
          }
        }

        Text {
          id: countLabel
          anchors.right: parent.right
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          visible: !actionsRow.visible
          text: Commons.I18n.formatNumber(modelData.count)
          textFormat: Text.PlainText
          color: parent.current ? root.accentColor : root.faintColor
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        MouseArea {
          anchors.fill: parent
          anchors.rightMargin: Style.space(56)
          enabled: !(modelData.managed && root.renamingId === modelData.id)
          cursorShape: Qt.PointingHandCursor
          onClicked: Plugin.Store.setUi({ selectedTagId: modelData.id })
        }
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 1
      color: root.borderColor
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(6)

      TextField {
        id: newTagField
        Layout.fillWidth: true
        text: root.newTagText
        placeholderText: strings.t("tags.addPlaceholder")
        foreground: root.textColor
        accent: root.accentColor
        onTextChanged: root.newTagText = text
        onAccepted: root.submitNewTag()
        Keys.onEscapePressed: function(event) {
          root.newTagText = ""
          event.accepted = true
        }
      }

      PanelActionButton {
        iconText: "󰐕"
        size: Style.space(28)
        foreground: root.accentColor
        tooltipText: strings.t("tags.add")
        enabled: !Plugin.Store.readOnly
        onClicked: root.submitNewTag()
      }
    }

    Text {
      Layout.fillWidth: true
      visible: root.error !== ""
      text: root.error
      textFormat: Text.PlainText
      color: root.urgentColor
      wrapMode: Text.Wrap
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }

  function commitRename(id, text) {
    if (root.renamingId !== id) return
    root.renamingId = ""
    var code = Plugin.Store.renameTag(id, text)
    if (code !== "") root.reportError(code)
  }

  ConfirmDialog {
    id: deleteConfirm
    anchors.fill: parent
    z: 20
    opened: root.deleteTarget !== null
    selectedIndex: 1
    message: root.deleteTarget
      ? strings.t("tags.deleteConfirm").arg(root.deleteTarget.name)
      : ""
    confirmText: strings.t("tags.delete")
    cancelText: strings.t("common.cancel")
    foreground: root.textColor
    background: Commons.Color.popups.background
    fontFamily: Style.font.family
    onOpenedChanged: {
      if (opened) {
        forceActiveFocus()
      }
    }
    onCanceled: root.deleteTarget = null
    onConfirmed: {
      if (root.deleteTarget) Plugin.Store.deleteTag(root.deleteTarget.id)
      root.deleteTarget = null
    }
    Keys.onPressed: function(event) {
      handleKey(event)
      event.accepted = true
    }
  }
}
