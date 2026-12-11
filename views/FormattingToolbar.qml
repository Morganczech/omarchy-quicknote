import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../Model.js" as Model

// Markdown formatting for the plain-text editor. Every button edits the
// TextArea's text and restores the selection, so undo keeps working.
// The body stays plain text: user content is never fed to a rich-text item.
Rectangle {
  id: root

  property var target: null
  property var strings
  property string statusText: ""
  property color statusColor: Commons.Color.popups.text
  property bool readOnly: false

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(textColor, 0.62)
  readonly property color accentColor: Commons.Color.accent

  radius: Style.cornerRadius
  color: Util.alpha(textColor, 0.04)
  border.width: Style.normalBorderWidth
  border.color: Util.alpha(textColor, 0.12)
  implicitHeight: tools.implicitHeight + Style.space(8)

  function applyWrap(prefix, suffix, placeholder) {
    if (!target || readOnly) return
    var result = Model.wrapSelection(target.text, target.selectionStart, target.selectionEnd, prefix, suffix, placeholder)
    target.text = result.text
    target.select(result.selStart, result.selEnd)
    target.forceActiveFocus()
  }

  function applyLines(buildPrefix) {
    if (!target || readOnly) return
    var result = Model.prefixLines(target.text, target.selectionStart, target.selectionEnd, buildPrefix)
    target.text = result.text
    target.select(result.selStart, result.selEnd)
    target.forceActiveFocus()
  }

  function bulletList() {
    applyLines(function() { return "- " })
  }

  function numberedList() {
    applyLines(function(i) { return (i + 1) + ". " })
  }

  function codeBlock() {
    applyWrap("```\n", "\n```", strings ? strings.t("format.codePlaceholder") : "")
  }

  RowLayout {
    id: tools
    anchors.fill: parent
    anchors.margins: Style.space(4)
    spacing: Style.space(2)

  PanelActionButton {
    iconText: "B"
    size: Style.space(26)
    fontSize: Style.font.body
    foreground: root.textColor
    tooltipText: root.strings.t("format.bold")
    enabled: !root.readOnly
    onClicked: root.applyWrap("**", "**", root.strings.t("format.placeholder"))
  }

  PanelActionButton {
    iconText: "I"
    size: Style.space(26)
    fontSize: Style.font.body
    foreground: root.textColor
    tooltipText: root.strings.t("format.italic")
    enabled: !root.readOnly
    onClicked: root.applyWrap("*", "*", root.strings.t("format.placeholder"))
  }

  PanelActionButton {
    iconText: "U"
    size: Style.space(26)
    fontSize: Style.font.body
    foreground: root.textColor
    tooltipText: root.strings.t("format.underline")
    enabled: !root.readOnly
    onClicked: root.applyWrap("++", "++", root.strings.t("format.placeholder"))
  }

  Rectangle {
    Layout.preferredWidth: 1
    Layout.preferredHeight: Style.space(16)
    Layout.leftMargin: Style.space(4)
    Layout.rightMargin: Style.space(4)
    color: Util.alpha(root.textColor, 0.16)
  }

  PanelActionButton {
    iconText: "•"
    size: Style.space(26)
    fontSize: Style.font.body
    foreground: root.textColor
    tooltipText: root.strings.t("format.bullets")
    enabled: !root.readOnly
    onClicked: root.bulletList()
  }

  PanelActionButton {
    iconText: "1."
    size: Style.space(26)
    fontSize: Style.font.bodySmall
    foreground: root.textColor
    tooltipText: root.strings.t("format.numbered")
    enabled: !root.readOnly
    onClicked: root.numberedList()
  }

  PanelActionButton {
    iconText: "</>"
    size: Style.space(30)
    fontSize: Style.font.caption
    foreground: root.textColor
    tooltipText: root.strings.t("format.code")
    enabled: !root.readOnly
    onClicked: root.applyWrap("`", "`", root.strings.t("format.codePlaceholder"))
  }

  PanelActionButton {
    iconText: "{ }"
    size: Style.space(30)
    fontSize: Style.font.caption
    foreground: root.textColor
    tooltipText: root.strings.t("format.codeBlock")
    enabled: !root.readOnly
    onClicked: root.codeBlock()
  }

  Item { Layout.fillWidth: true }

  Text {
    Layout.rightMargin: Style.space(2)
    text: root.statusText
    textFormat: Text.PlainText
    color: root.statusColor
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }
  }
}
