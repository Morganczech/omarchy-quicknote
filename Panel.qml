import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model
import "views"

// The popup. KeyboardPanel gives it the bar anchoring, focus handling and
// outside-click dismissal; this file owns the shell around the two tabs.
Panel {
  id: root
  moduleName: "gruut.quicknote"
  ipcTarget: "gruut.quicknote"
  // The bar widget owns the single IPC handler; this panel must not claim it
  // a second time.
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(textColor, 0.62)
  readonly property color faintColor: Util.alpha(textColor, 0.38)
  readonly property color borderColor: Util.alpha(textColor, 0.12)
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent

  readonly property bool notesExpanded: Store.ui.activeTab === Model.TAB_NOTES && Store.ui.editorExpanded
  readonly property bool showSidebar: !notesExpanded
  readonly property bool hasBanner: Store.loadError !== "" && !bannerDismissed

  property bool bannerDismissed: false
  property string pluginVersion: ""

  readonly property string manifestPath: {
    var url = Qt.resolvedUrl("manifest.json").toString()
    return url.indexOf("file://") === 0 ? decodeURIComponent(url.slice(7)) : ""
  }

  function readManifestVersion(text) {
    var version = ""
    try {
      var data = JSON.parse(text)
      if (data && typeof data.version === "string")
        version = data.version.trim()
    } catch (error) {
      version = ""
    }
    pluginVersion = version.length > 0 && version.length <= 64 ? version : ""
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  readonly property var tr: strings

  // The panel content lives in its own component, so its ids are not visible
  // here. The content registers itself once it exists.
  property var contentApi: null

  function setTab(tab) {
    if (tab === Store.ui.activeTab) return
    if (contentApi) contentApi.flush()
    Store.setUi({ activeTab: tab })
    if (contentApi) contentApi.focusCurrent()
  }

  // Pending edits must land as soon as the popup goes away.
  onOpenedChanged: {
    if (!opened) {
      if (contentApi) contentApi.flush()
      Store.flush()
      return
    }
    if (contentApi) contentApi.focusCurrent()
  }

  // A corrupt or too-new file changes what the panel can do; show the banner
  // again rather than keeping a stale dismissal.
  Connections {
    target: Store
    function onLoadErrorChanged() { root.bannerDismissed = false }
  }

  FileView {
    id: manifestFile
    path: root.manifestPath
    watchChanges: false
    printErrors: false
    onLoaded: root.readManifestVersion(manifestFile.text())
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(1040))
    contentHeight: panel.fittedContentHeight(Style.space(705))

    content: Item {
      id: contentRoot

      implicitWidth: Style.space(1000)
      implicitHeight: Style.space(660)

      function flush() {
        if (notesView) notesView.flushDraft()
      }

      function focusCurrent() {
        Qt.callLater(function() {
          if (Store.ui.activeTab === Model.TAB_TASKS) {
            if (tasksView) tasksView.focusAdd()
          } else if (notesView) {
            notesView.focusEditor()
          }
        })
      }

      Component.onCompleted: {
        root.contentApi = contentRoot
        if (root.opened) focusCurrent()
      }

      Component.onDestruction: {
        if (root.contentApi === contentRoot) root.contentApi = null
      }

      ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---- banner ---------------------------------------------------------
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: bannerRow.implicitHeight + Style.space(14)
          visible: root.hasBanner
          color: Commons.Color.urgent
          opacity: 0.92

          RowLayout {
            id: bannerRow
            anchors.fill: parent
            anchors.leftMargin: Style.space(14)
            anchors.rightMargin: Style.space(8)
            spacing: Style.space(8)

            Text {
              Layout.fillWidth: true
              text: Store.loadError === "future"
                ? strings.t("banner.future")
                : Store.loadError === "corrupt"
                  ? strings.t("banner.corrupt").arg(Store.backupPath)
                  : Store.loadError === "corrupt-kept"
                    ? strings.t("banner.corruptKept")
                    : strings.t("banner.read")
              textFormat: Text.PlainText
              elide: Text.ElideMiddle
              color: Commons.Color.popups.background
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            PanelActionButton {
              iconText: "󰅖"
              size: Style.space(24)
              fontSize: Style.font.caption
              foreground: Commons.Color.popups.background
              tooltipText: strings.t("common.close")
              onClicked: root.bannerDismissed = true
            }
          }
        }

        // ---- header ---------------------------------------------------------
        Item {
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(58)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Style.space(14)
            anchors.rightMargin: Style.space(10)
            spacing: Style.space(6)

            Rectangle {
              Layout.alignment: Qt.AlignVCenter
              radius: Style.cornerRadius
              color: Util.alpha(root.textColor, 0.05)
              border.width: Style.normalBorderWidth
              border.color: root.borderColor
              implicitWidth: tabRow.implicitWidth + Style.space(6)
              implicitHeight: tabRow.implicitHeight + Style.space(6)

              Row {
                id: tabRow
                x: Style.space(3)
                y: Style.space(3)
                spacing: Style.space(2)

                Button {
                  iconText: "󰆒"
                  text: strings.t("tabs.tasks")
                  selected: Store.ui.activeTab === Model.TAB_TASKS
                  foreground: root.textColor
                  accent: root.accentColor
                  onClicked: root.setTab(Model.TAB_TASKS)
                }

                Button {
                  iconText: "󰈙"
                  text: strings.t("tabs.notes")
                  selected: Store.ui.activeTab === Model.TAB_NOTES
                  foreground: root.textColor
                  accent: root.accentColor
                  onClicked: root.setTab(Model.TAB_NOTES)
                }
              }
            }

            Item { Layout.fillWidth: true }

            Text {
              Layout.alignment: Qt.AlignVCenter
              visible: root.pluginVersion !== ""
              text: root.pluginVersion
              textFormat: Text.PlainText
              color: root.dimColor
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Rectangle {
              Layout.preferredWidth: shortcut.implicitWidth + Style.space(14)
              Layout.preferredHeight: shortcut.implicitHeight + Style.space(8)
              radius: Style.cornerRadius
              color: "transparent"
              border.width: Style.normalBorderWidth
              border.color: root.borderColor

              Text {
                id: shortcut
                anchors.centerIn: parent
                text: "Super + N"
                textFormat: Text.PlainText
                color: root.dimColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }

            PanelActionButton {
              iconText: "󰅖"
              foreground: root.dimColor
              tooltipText: strings.t("panel.close")
              onClicked: root.close()
            }
          }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 1
          color: root.borderColor
        }

        // ---- body -----------------------------------------------------------
        RowLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: 0

          Item {
            Layout.preferredWidth: Style.space(295)
            Layout.fillHeight: true
            visible: root.showSidebar

            TasksSidebar {
              anchors.fill: parent
              anchors.margins: Style.space(12)
              visible: Store.ui.activeTab === Model.TAB_TASKS
              strings: root.tr
            }

            NotesSidebar {
              anchors.fill: parent
              anchors.margins: Style.space(12)
              visible: Store.ui.activeTab === Model.TAB_NOTES
              strings: root.tr
            }
          }

          Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            visible: root.showSidebar
            color: root.borderColor
          }

          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            TasksView {
              id: tasksView
              anchors.fill: parent
              anchors.margins: Style.space(16)
              visible: Store.ui.activeTab === Model.TAB_TASKS
              strings: root.tr
            }

            NotesView {
              id: notesView
              anchors.fill: parent
              anchors.margins: Style.space(16)
              visible: Store.ui.activeTab === Model.TAB_NOTES
              strings: root.tr
            }
          }
        }
      }
    }
  }
}
