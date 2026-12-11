import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import ".." as Plugin
import "../Model.js" as Model

// Notes editor: editable title, formatting toolbar, autosaving plain-text body.
Item {
  id: root

  property var strings

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(textColor, 0.62)
  readonly property color faintColor: Util.alpha(textColor, 0.38)
  readonly property color borderColor: Util.alpha(textColor, 0.12)
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent

  property string noteId: ""
  property string draftTitle: ""
  property string draftContent: ""
  property bool dirty: false
  property bool writing: false
  property int savedTick: 0
  property bool loading: false
  property bool tooLong: false
  property string localError: ""
  property real savedAt: 0
  property bool deleteOpen: false

  readonly property var note: Model.findNote(Plugin.Store.data, root.noteId)
  readonly property bool readOnly: Plugin.Store.readOnly
  readonly property bool expanded: Plugin.Store.ui.editorExpanded

  readonly property string statusText: {
    var tick = root.savedTick
    if (tick < 0) return ""
    if (root.localError !== "") return root.localError
    if (root.tooLong) return strings.t("notes.tooLong")
    if (root.dirty || root.writing) return strings.t("notes.saving")
    if (Plugin.Store.saveState === "error" && root.savedAt === 0) return strings.t("notes.saveError")
    if (root.savedAt > 0) {
      var rel = Model.relativeTime(root.savedAt, Date.now())
      if (rel.kind === "now") return strings.t("notes.saved")
      var locale = Qt.locale(Commons.I18n.formatLocale)
      var clock = new Date(root.savedAt).toLocaleTimeString(locale, { hour: "2-digit", minute: "2-digit" })
      return strings.t("notes.savedAt").arg(clock)
    }
    return ""
  }

  readonly property color statusColor: root.localError !== "" || root.tooLong
    || (Plugin.Store.saveState === "error" && root.savedAt === 0)
    ? root.urgentColor
    : root.faintColor

  function selectNote(id) {
    if (id === root.noteId) return
    flushDraft()
    root.noteId = id
    loadFromStore()
  }

  function loadFromStore() {
    var current = Model.findNote(Plugin.Store.data, root.noteId)
    root.loading = true
    root.draftTitle = current ? current.title : ""
    root.draftContent = current ? current.content : ""
    titleInput.text = root.draftTitle
    editor.text = root.draftContent
    root.loading = false
    root.dirty = false
    root.writing = false
    root.tooLong = false
    root.localError = ""
    root.savedAt = 0
  }

  function maybeReload() {
    if (root.loading || root.dirty) return
    var current = root.note
    if (!current) {
      if (root.noteId !== "") {
        root.noteId = ""
        loadFromStore()
      }
      return
    }
    if (current.id !== root.noteId) return
    if (current.title === root.draftTitle && current.content === root.draftContent) return
    loadFromStore()
  }

  function markDirty() {
    if (root.loading) return
    root.dirty = true
    root.tooLong = root.draftContent.length > Model.LIMITS.noteContent
    root.localError = ""
    if (!root.tooLong && !root.readOnly && root.noteId !== "") saveTimer.restart()
  }

  function save() {
    if (!root.dirty || root.noteId === "" || root.readOnly) return
    if (root.tooLong) {
      root.localError = strings.t("notes.tooLong")
      return
    }
    var code = Plugin.Store.updateNote(root.noteId, { title: root.draftTitle, content: root.draftContent })
    if (code !== "") {
      root.localError = strings.t("errors." + code)
      return
    }
    // "Saved" waits for the file. updateNote only marks the store dirty.
    root.dirty = false
    root.writing = true
    root.localError = ""
  }

  // Called by the panel before closing or switching tabs, so the debounce
  // window never swallows the last keystrokes.
  function flushDraft() {
    saveTimer.stop()
    save()
  }

  function focusEditor() {
    editor.forceActiveFocus()
  }

  Timer {
    id: saveTimer
    interval: 500
    onTriggered: root.save()
  }

  // One shot, so "just now" becomes a clock time without a timer that
  // keeps running after the popup is closed for long.
  Timer {
    interval: 60000
    repeat: false
    running: root.savedAt > 0 && !root.writing && !root.dirty && (Date.now() - root.savedAt) < 60000
    onTriggered: root.savedTick++
  }

  Component.onCompleted: root.selectNote(Plugin.Store.ui.selectedNoteId)

  Connections {
    target: Plugin.Store
    function onUiChanged() {
      if (Plugin.Store.ui.selectedNoteId !== root.noteId)
        root.selectNote(Plugin.Store.ui.selectedNoteId)
    }
    function onDataChanged() {
      root.maybeReload()
    }
    function onSaveStateChanged() {
      if (!root.writing) return
      if (Plugin.Store.saveState === "saved") {
        root.writing = false
        root.savedAt = Plugin.Store.savedAt
      } else if (Plugin.Store.saveState === "error") {
        root.writing = false
        root.localError = strings.t("notes.saveError")
      }
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(8)

    // ---- header -------------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(6)

      Item {
        Layout.fillWidth: true
        Layout.preferredHeight: Style.space(34)

        TextInput {
          id: titleInput
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          height: implicitHeight
          color: root.textColor
          selectionColor: Util.alpha(root.accentColor, 0.4)
          selectedTextColor: root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          font.bold: true
          readOnly: root.readOnly
          selectByMouse: true
          clip: true
          onTextChanged: {
            if (root.loading) return
            root.draftTitle = text
            root.markDirty()
          }
          Keys.onReturnPressed: function(event) {
            editor.forceActiveFocus()
            event.accepted = true
          }
          Keys.onEscapePressed: function(event) {
            editor.forceActiveFocus()
            event.accepted = true
          }
        }

        Text {
          anchors.fill: parent
          anchors.leftMargin: 1
          verticalAlignment: Text.AlignVCenter
          visible: titleInput.text === ""
          text: root.strings.t("notes.titlePlaceholder")
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: root.faintColor
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          font.bold: true
        }
      }

      PanelActionButton {
        iconText: "⛶"
        size: Style.space(28)
        fontSize: Style.font.body
        foreground: root.dimColor
        tooltipText: root.expanded ? root.strings.t("notes.collapse") : root.strings.t("notes.expand")
        onClicked: Plugin.Store.setUi({ editorExpanded: !root.expanded })
      }

      PanelActionButton {
        iconText: "󰆴"
        size: Style.space(28)
        fontSize: Style.font.bodySmall
        foreground: Util.alpha(root.urgentColor, 0.9)
        tooltipText: root.strings.t("notes.delete")
        enabled: root.noteId !== "" && !root.readOnly
        onClicked: root.deleteOpen = true
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 1
      color: root.borderColor
    }

    FormattingToolbar {
      id: formatting
      Layout.fillWidth: true
      target: editor
      strings: root.strings
      statusText: root.statusText
      statusColor: root.statusColor
      readOnly: root.readOnly
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.fillHeight: true
      radius: Style.cornerRadius
      color: Util.alpha(root.textColor, 0.03)
      border.width: Style.normalBorderWidth
      border.color: root.borderColor
      clip: true

      ScrollView {
        anchors.fill: parent
        anchors.margins: Style.space(12)
        clip: true

        TextArea {
          id: editor
          width: parent.width
          placeholderText: root.strings.t("notes.bodyPlaceholder")
          placeholderTextColor: root.faintColor
          color: root.textColor
          selectionColor: Util.alpha(root.accentColor, 0.4)
          selectedTextColor: root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          wrapMode: TextArea.Wrap
          readOnly: root.readOnly
          background: null
          leftPadding: 0
          topPadding: 0
          rightPadding: 0
          bottomPadding: 0
          selectByMouse: true
          onTextChanged: {
            if (root.loading) return
            root.draftContent = text
            root.markDirty()
          }
          Keys.onPressed: function(event) {
            if (event.modifiers & Qt.ControlModifier) {
              if (event.key === Qt.Key_B) { formatting.applyWrap("**", "**", root.strings.t("format.placeholder")); event.accepted = true }
              else if (event.key === Qt.Key_I) { formatting.applyWrap("*", "*", root.strings.t("format.placeholder")); event.accepted = true }
              else if (event.key === Qt.Key_U) { formatting.applyWrap("++", "++", root.strings.t("format.placeholder")); event.accepted = true }
            }
          }
        }
      }

      Text {
        anchors.centerIn: parent
        visible: root.noteId === ""
        text: root.strings.t("notes.selectHint")
        textFormat: Text.PlainText
        color: root.faintColor
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  ConfirmDialog {
    id: deleteConfirm
    anchors.fill: parent
    z: 20
    opened: root.deleteOpen
    selectedIndex: 1
    message: root.strings.t("notes.deleteConfirm")
    confirmText: root.strings.t("notes.delete")
    cancelText: root.strings.t("common.cancel")
    foreground: root.textColor
    background: Commons.Color.popups.background
    fontFamily: Style.font.family
    onOpenedChanged: if (opened) forceActiveFocus()
    onCanceled: root.deleteOpen = false
    onConfirmed: {
      root.deleteOpen = false
      if (root.noteId !== "") Plugin.Store.deleteNote(root.noteId)
    }
    Keys.onPressed: function(event) {
      handleKey(event)
      event.accepted = true
    }
  }
}
