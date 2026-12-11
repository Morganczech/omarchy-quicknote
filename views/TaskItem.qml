import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// One task card: checkbox, title, tag pills and the hover actions.
// The card never touches the store; TasksView decides what a click means.
Item {
  id: root

  property string title: ""
  property var badges: []
  property bool completed: false
  property bool selected: false
  property bool editable: true
  property bool readOnly: false
  property string editTooltip: ""
  property string tagsTooltip: ""
  property string deleteTooltip: ""

  signal toggled()
  signal titleEdited(string title)
  signal tagsRequested()
  signal deleteRequested()
  signal activated()

  property bool editing: false

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(textColor, 0.62)
  readonly property color faintColor: Util.alpha(textColor, 0.38)
  readonly property color borderColor: Util.alpha(textColor, 0.12)
  readonly property color accentColor: Commons.Color.accent

  implicitHeight: Style.space(completed ? 52 : 60)
  height: implicitHeight

  Rectangle {
    anchors.fill: parent
    radius: Style.cornerRadius
    color: root.selected
      ? Style.selectedFillFor(root.textColor, root.accentColor)
      : hovered
        ? Style.hoverFillFor(root.textColor, root.accentColor)
        : (root.completed ? Util.alpha(root.textColor, 0.03) : Util.alpha(root.textColor, 0.045))
    border.width: Style.normalBorderWidth
    border.color: root.selected ? Util.alpha(root.accentColor, 0.45) : root.borderColor
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  }

  HoverHandler { id: hover }
  readonly property alias hovered: hover.hovered

  // ---- checkbox -----------------------------------------------------------
  Rectangle {
    id: checkbox
    width: Style.space(18)
    height: Style.space(18)
    radius: Style.space(4)
    anchors.left: parent.left
    anchors.leftMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    color: root.completed ? root.accentColor : "transparent"
    border.width: Style.normalBorderWidth
    border.color: root.completed ? root.accentColor : Util.alpha(root.textColor, 0.45)

    Text {
      anchors.centerIn: parent
      visible: root.completed
      text: "󰄬"
      textFormat: Text.PlainText
      color: Commons.Color.popups.background
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: root.toggled()
    }
  }

  // ---- hover actions ------------------------------------------------------
  Row {
    id: actions
    anchors.right: parent.right
    anchors.rightMargin: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(2)
    visible: !root.editing && (hover.hovered || root.selected)

    PanelActionButton {
      visible: root.editable && !root.completed
      iconText: "󰏫"
      size: Style.space(24)
      fontSize: Style.font.bodySmall
      foreground: root.dimColor
      tooltipText: root.editTooltip
      onClicked: root.beginEdit()
    }

    PanelActionButton {
      iconText: "\uf02b"
      size: Style.space(24)
      fontSize: Style.font.bodySmall
      foreground: root.dimColor
      tooltipText: root.tagsTooltip
      onClicked: root.tagsRequested()
    }

    PanelActionButton {
      iconText: "󰆴"
      size: Style.space(24)
      fontSize: Style.font.bodySmall
      foreground: Util.alpha(Commons.Color.urgent, 0.9)
      tooltipText: root.deleteTooltip
      onClicked: root.deleteRequested()
    }
  }

  // ---- tag pills ----------------------------------------------------------
  Row {
    id: badgesRow
    anchors.right: actions.left
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(4)
    visible: !root.editing && root.badges.length > 0

    readonly property int shown: Math.min(root.badges.length, 3)
    readonly property int hidden: root.badges.length - shown

    Repeater {
      model: root.badges.slice(0, badgesRow.shown)

      delegate: Rectangle {
        required property string modelData
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: pill.implicitWidth + Style.space(12)
        implicitHeight: pill.implicitHeight + Style.space(4)
        radius: height / 2
        color: Util.alpha(root.accentColor, 0.16)

        Text {
          id: pill
          anchors.centerIn: parent
          text: modelData
          textFormat: Text.PlainText
          color: root.accentColor
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      visible: badgesRow.hidden > 0
      implicitWidth: more.implicitWidth + Style.space(12)
      implicitHeight: more.implicitHeight + Style.space(4)
      radius: height / 2
      color: Util.alpha(root.textColor, 0.08)

      Text {
        id: more
        anchors.centerIn: parent
        text: "+" + badgesRow.hidden
        textFormat: Text.PlainText
        color: root.dimColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }

  // ---- title, or the inline editor ---------------------------------------
  // The container never changes visibility, so the horizontal layout is
  // stable even when the list creates delegates offscreen and shows them
  // later.
  Item {
    id: titleItem
    anchors.left: checkbox.right
    anchors.leftMargin: Style.space(10)
    anchors.right: badgesRow.visible ? badgesRow.left : actions.left
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    height: Style.space(24)

    Text {
      id: titleText
      anchors.fill: parent
      verticalAlignment: Text.AlignVCenter
      visible: !root.editing
      text: root.title
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: root.completed ? root.faintColor : root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.strikeout: root.completed

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
        onDoubleClicked: if (root.editable) root.beginEdit()
      }
    }

    TextField {
      id: editField
      anchors.fill: parent
      visible: root.editing
      verticalPadding: Style.space(2)
      foreground: root.textColor
      accent: root.accentColor
      onAccepted: root.commitEdit()
      onEditingFinished: if (root.editing) root.commitEdit()
      Keys.onEscapePressed: function(event) {
        root.editing = false
        event.accepted = true
      }
    }
  }

  function beginEdit() {
    if (!editable || completed) return
    editing = true
    editField.text = title
    Qt.callLater(function() {
      editField.forceActiveFocus()
      editField.selectAll()
    })
  }

  function commitEdit() {
    if (!editing) return
    editing = false
    var next = editField.text.trim()
    if (next !== "" && next !== title) root.titleEdited(next)
  }
}
