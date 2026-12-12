import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Same shape as the shell confirm dialog, but each button grows with its
// label. The shell dialog fixes both buttons at one width, so a longer
// translation such as "Smazat poznámku" paints outside the border.
Item {
  id: root

  property bool opened: false
  property string message: ""
  property string cancelText: Commons.I18n.t("common.cancel")
  property string confirmText: Commons.I18n.t("common.confirm")
  property int selectedIndex: 1
  property color background: Commons.Color.background
  property color foreground: Commons.Color.foreground
  property color scrim: Util.alpha(Commons.Color.background, 0.7)
  property color selectedBackground: Util.alpha(Commons.Color.foreground, 0.08)
  property color selectedText: Commons.Color.accent
  property string fontFamily: Style.font.family
  property int cornerRadius: Style.cornerRadius

  signal canceled()
  signal confirmed()

  function handleKey(event) {
    if (!root.opened) return false

    if (event.key === Qt.Key_Escape) {
      root.canceled()
      return true
    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.text === "h" || event.text === "l" || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      root.selectedIndex = root.selectedIndex === 0 ? 1 : 0
      return true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (root.selectedIndex === 0) root.canceled()
      else root.confirmed()
      return true
    }

    return false
  }

  visible: opened

  Rectangle {
    anchors.fill: parent
    color: root.scrim

    MouseArea { anchors.fill: parent; onClicked: root.canceled() }

    BorderSurface {
      id: card
      readonly property real buttonSpan: cancelButton.width + confirmButton.width + Style.space(10)
      width: Math.min(parent.width - Style.space(32), Math.max(Style.space(370), buttonSpan + Style.space(36)))
      height: card.contentTopInset + card.contentBottomInset + messageText.implicitHeight + Style.space(20) + Style.space(34)
      anchors.centerIn: parent
      color: root.background
      borderSpec: Border.flat(root.selectedText, Style.normalBorderWidth)
      padding: Style.space(18)
      radius: root.cornerRadius

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        Text {
          id: messageText
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          text: root.message
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.title
          wrapMode: Text.WordWrap
        }

        Row {
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          spacing: Style.space(10)

          BorderSurface {
            id: cancelButton
            readonly property bool selected: root.selectedIndex === 0
            width: Math.max(Style.space(88), cancelLabel.implicitWidth + Style.space(28))
            height: Style.space(34)
            color: selected ? root.selectedBackground : "transparent"
            borderSpec: Border.flat(selected ? root.selectedText : Util.alpha(root.foreground, 0.38), Style.normalBorderWidth)
            radius: 0

            Text {
              id: cancelLabel
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: root.cancelText
              color: cancelButton.selected ? root.selectedText : root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = 0
              onClicked: root.canceled()
            }
          }

          BorderSurface {
            id: confirmButton
            readonly property bool selected: root.selectedIndex === 1
            width: Math.max(Style.space(88), confirmLabel.implicitWidth + Style.space(28))
            height: Style.space(34)
            color: selected ? Util.alpha(Commons.Color.urgent, 0.22) : "transparent"
            borderSpec: Border.flat(selected ? Commons.Color.urgent : Util.alpha(Commons.Color.urgent, 0.56), Style.normalBorderWidth)
            radius: 0

            Text {
              id: confirmLabel
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: root.confirmText
              color: confirmButton.selected ? Commons.Color.urgent : root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = 1
              onClicked: root.confirmed()
            }
          }
        }
      }
    }
  }
}
