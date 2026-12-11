import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import ".." as Plugin
import "../Model.js" as Model

// Left column of the notes view: new note button and the list, newest first.
Item {
  id: root

  property var strings

  readonly property color textColor: Commons.Color.popups.text
  readonly property color faintColor: Util.alpha(textColor, 0.38)
  readonly property color borderColor: Util.alpha(textColor, 0.12)
  readonly property color accentColor: Commons.Color.accent
  readonly property var notes: Plugin.Store.notes

  function timeLabel(ms) {
    var rel = Model.relativeTime(ms)
    if (rel.kind === "none") return ""
    if (rel.kind === "now") return strings.t("time.now")
    if (rel.kind === "yesterday") return strings.t("time.yesterday")
    var locale = Qt.locale(Commons.I18n.formatLocale)
    var date = new Date(rel.ts)
    if (rel.kind === "time") return date.toLocaleTimeString(locale, { hour: "2-digit", minute: "2-digit" })
    return date.toLocaleDateString(locale, { day: "numeric", month: "numeric" })
  }

  function noteTitle(note) {
    return note.title !== "" ? note.title : strings.t("notes.untitled")
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(8)

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: newNoteRow.implicitHeight + Style.space(16)
      radius: Style.cornerRadius
      color: newNoteHover.hovered ? Style.hoverFillFor(root.textColor, root.accentColor) : Util.alpha(root.textColor, 0.05)
      border.width: Style.normalBorderWidth
      border.color: root.borderColor

      HoverHandler { id: newNoteHover }

      Row {
        id: newNoteRow
        anchors.centerIn: parent
        spacing: Style.space(6)

        Text {
          text: "+"
          textFormat: Text.PlainText
          color: root.accentColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          text: strings.t("notes.new")
          textFormat: Text.PlainText
          color: root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }

      MouseArea {
        anchors.fill: parent
        enabled: !Plugin.Store.readOnly
        cursorShape: Qt.PointingHandCursor
        onClicked: Plugin.Store.addNote(strings.t("notes.untitled"))
      }
    }

    ListView {
      id: notesList
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      spacing: Style.space(2)
      model: root.notes

      delegate: Item {
        required property var modelData
        width: notesList.width
        height: Style.space(52)

        readonly property bool current: Plugin.Store.ui.selectedNoteId === modelData.id

        Rectangle {
          anchors.fill: parent
          radius: Style.cornerRadius
          color: parent.current
            ? Style.selectedFillFor(root.textColor, root.accentColor)
            : (hover.hovered ? Style.hoverFillFor(root.textColor, root.accentColor) : "transparent")
          border.width: parent.current ? Style.normalBorderWidth : 0
          border.color: Util.alpha(root.accentColor, 0.5)
        }

        HoverHandler { id: hover }

        Column {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1

          Text {
            width: parent.width
            text: root.noteTitle(modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: parent.parent.current ? root.accentColor : root.textColor
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }

          Text {
            width: parent.width
            text: root.timeLabel(modelData.updatedAt)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.faintColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: Plugin.Store.setUi({ selectedNoteId: modelData.id })
        }
      }
    }

    Text {
      Layout.fillWidth: true
      visible: root.notes.length === 0
      text: strings.t("notes.emptyList")
      textFormat: Text.PlainText
      color: root.faintColor
      wrapMode: Text.Wrap
      horizontalAlignment: Text.AlignHCenter
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
}
