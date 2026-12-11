import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar entry point: icon, label and the active task count. The popup itself is
// loaded on first use so an untouched bar widget costs one label binding.
BarWidget {
  id: root
  moduleName: "gruut.quicknote"

  // A toggle may arrive before the panel file has finished loading; remember
  // it and open as soon as the item exists.
  property bool pendingOpen: false

  readonly property bool compactBar: setting("compactBar", false) === true
  readonly property bool vertical: bar ? bar.vertical === true : false
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property int taskCount: Store.activeCount
  readonly property string label: root.vertical || root.compactBar
    ? "☷ " + Commons.I18n.formatNumber(root.taskCount)
    : "☷ " + strings.t("bar.label") + " " + Commons.I18n.formatNumber(root.taskCount)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function ensurePanel() {
    if (!panelLoader.active) panelLoader.active = true
  }

  function open() {
    ensurePanel()
    if (panelLoader.item) panelLoader.item.open()
    else pendingOpen = true
  }

  function close() {
    pendingOpen = false
    if (panelLoader.item) panelLoader.item.close()
  }

  function togglePanel() {
    if (opened) close()
    else open()
  }

  // Forwarded so the bar's popout coordinator can ask this widget to step
  // aside for a sibling panel, the way the clock does.
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
    else close()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.label
    active: root.opened
    tooltipText: strings.t("bar.tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        Store.setUi({ activeTab: "tasks" })
        root.open()
      } else {
        root.togglePanel()
      }
    }
  }

  Loader {
    id: panelLoader
    active: false
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
      if (root.pendingOpen) {
        root.pendingOpen = false
        root.open()
      }
    }
  }

  ShellIpc {
    target: "gruut.quicknote"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
  }
}
