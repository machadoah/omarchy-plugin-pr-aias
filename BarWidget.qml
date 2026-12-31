import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar entry for the PRaias plugin. The panel owns the data, timers and actions;
// this widget forwards the bar identity and exposes the open/close shape the
// shell uses for summon/hide/toggle routing.
BarWidget {
  id: root
  moduleName: "io.github.machadoah.omarchy-plugin-pr-aias"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() {
    if (panelLoader.item && panelLoader.item.openFromHotkey) panelLoader.item.openFromHotkey()
  }

  function close() {
    if (!panelLoader.item) return
    // Outside-click dismissal goes through the panel's requestDismiss(), so a
    // pinned panel stays open until Esc, its bar icon, IPC or an action closes
    // it explicitly.
    if (panelLoader.item.requestDismiss) panelLoader.item.requestDismiss()
    else if (panelLoader.item.close) panelLoader.item.close()
  }

  function togglePanel() {
    if (panelLoader.item && panelLoader.item.toggle) panelLoader.item.toggle()
  }

  function refresh() {
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh(true)
  }

  // Forwarded so this widget can stand in for the panel as the bar's popout
  // identity: Bar.requestPopout prefers closeForPopoutSwitch over close, and
  // KeyboardPanel reads popoutSwitchClosing back off its owner.
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (!panelLoader.item) return
    if (panelLoader.item.close) panelLoader.item.close()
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

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: panelLoader.item && panelLoader.item.barIcon ? panelLoader.item.barIcon : "󰓂"
    labelText: root.vertical ? "" : (panelLoader.item ? panelLoader.item.barCountText : "")
    slotSize: Style.bar.iconSlot
    active: panelLoader.item ? panelLoader.item.barActive === true : false
    tooltipText: panelLoader.item && panelLoader.item.barTooltip
      ? panelLoader.item.barTooltip
      : strings.t("app.tooltip")

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.refresh()
      else root.togglePanel()
    }
  }
}
