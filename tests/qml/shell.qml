import QtQuick
import QtQuick.Window
import Quickshell
import qs.Commons
import "plugin" as PRs

// Offscreen keyboard/navigation flow for the real Panel.qml. Every helper
// invocation runs in demo mode (no GitHub/GitLab traffic, no credentials);
// key events are delivered through the real PanelKeyCatcher signals.
ShellRoot {
  id: shellRoot

  property string phase: "waitList"
  property var keyItem: null
  property int steps: 0
  property int checks: 0

  readonly property string pluginId: "io.github.machadoah.omarchy-plugin-pr-aias"

  function fail(message) {
    console.error("QML_FLOW_FAIL: " + message)
    Qt.exit(1)
  }

  function expect(condition, message) {
    if (!condition) {
      fail(message)
      return false
    }
    checks++
    return true
  }

  function findObject(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    if (item.item && item.item !== item) {
      var loaded = findObject(item.item, name)
      if (loaded) return loaded
    }
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findObject(kids[i], name)
      if (found) return found
    }
    return null
  }

  function backdrop() {
    return findObject(panel.keyContent, "prMenuBackdrop")
  }

  function tick() {
    steps++
    if (!keyItem) keyItem = panel.keyContent
    if (phase === "waitList") {
      if (!panel.opened) panel.openFromHotkey()
      if (panel.data !== null && panel.rowsData.length > 0 && keyItem) {
        if (!expect(panel.rowsData.length > 0, "demo list should have rows")) return
        if (!expect(panel.selectedId !== "", "list should select a row")) return
        var first = panel.selectedId
        keyItem.moveRequested(0, 1)
        if (!expect(panel.selectedId !== "" && panel.rowsData.length > 1, "j should keep a row selected")) return
        keyItem.moveRequested(0, -1)
        if (!expect(panel.selectedId === first, "k should return to the first row")) return
        phase = "filterClickOutside"
      }
    } else if (phase === "filterClickOutside") {
      keyItem.textKey("f", 0)
      if (!expect(panel.filterOpen, "f should open the filter menu")) return
      var filterCard = findObject(panel.keyContent, "prFilterCard")
      if (!expect(filterCard !== null && filterCard.visible, "filter card should be visible")) return
      var back = backdrop()
      if (!expect(back !== null && back.visible, "menu backdrop should be visible")) return
      back.clicked(null)
      if (!expect(!panel.filterOpen, "clicking outside should close the filter menu")) return
      phase = "filterKeyboard"
    } else if (phase === "filterKeyboard") {
      keyItem.textKey("f", 0)
      if (!expect(panel.filterOpen, "filter should reopen")) return
      var before = panel.filterCursor
      keyItem.moveRequested(0, 1)
      if (!expect(panel.filterCursor === before + 1, "j should move the filter cursor")) return
      var expectedKey = panel.filterOptions[panel.filterCursor].key
      keyItem.activateRequested(0)
      if (!expect(!panel.filterOpen, "Enter should close the filter menu")) return
      if (!expect(panel.filterKey === expectedKey, "Enter should apply the highlighted filter")) return
      panel.clearScope()
      if (!expect(panel.filterKey === "all", "clearScope should restore all owners")) return
      phase = "settings"
    } else if (phase === "settings") {
      keyItem.textKey(",", 0)
      if (!expect(panel.settingsOpen, ", should open in-panel settings")) return
      var settingsCard = findObject(panel.keyContent, "prSettingsCard")
      if (!expect(settingsCard !== null && settingsCard.visible, "settings card should be visible")) return
      panel.settingsCursor = 0
      keyItem.activateRequested(0)
      if (!expect(panel.settings.refreshIntervalSec === 30, "refresh setting should cycle")) return
      keyItem.moveRequested(0, 1)
      if (!expect(panel.settingsCursor === 1, "j should move the settings cursor")) return
      keyItem.activateRequested(0)
      if (!expect(panel.settings.badge === "failing", "badge setting should cycle")) return
      keyItem.closeRequested()
      if (!expect(!panel.settingsOpen, "Esc should close settings")) return
      phase = "pin"
    } else if (phase === "pin") {
      keyItem.textKey("p", 0)
      if (!expect(panel.pinned, "p should pin the panel")) return
      panel.requestDismiss()
      if (!expect(panel.opened, "pinned panel should ignore outside dismissal")) return
      keyItem.textKey("p", 0)
      if (!expect(!panel.pinned, "p should unpin the panel")) return
      panel.requestDismiss()
      if (!expect(!panel.opened, "unpinned panel should close on outside dismissal")) return
      panel.openFromHotkey()
      if (!expect(panel.opened, "panel should reopen")) return
      phase = "detail"
    } else if (phase === "detail") {
      keyItem.activateRequested(0)
      if (!expect(panel.detailOpen, "Enter should open the detail view")) return
      phase = "waitDetail"
    } else if (phase === "waitDetail") {
      if (panel.detail !== null && panel.detailKey === panel.detailRequestKey) {
        if (!expect(panel.detail.title !== "", "detail should have a title")) return
        keyItem.moveRequested(-1, 0)
        if (!expect(!panel.detailOpen, "Left should leave the detail view")) return
        phase = "selectMergeable"
      }
    } else if (phase === "selectMergeable") {
      var rows = panel.rowsData
      var target = ""
      for (var i = 0; i < rows.length; i++) {
        var row = rows[i]
        if (row.type === "pr" && row.pr && row.pr.mergeable === "MERGEABLE"
            && row.pr.mergeStateStatus === "CLEAN" && row.pr.isDraft !== true
            && row.pr.reviewDecision !== "REVIEW_REQUIRED"
            && row.pr.reviewDecision !== "CHANGES_REQUESTED"
            && row.pr.checks && row.pr.checks.state === "success") {
          target = row.key
          break
        }
      }
      if (!expect(target !== "", "demo data should include a clean mergeable PR")) return
      panel.selectedId = target
      phase = "openMergeDetail"
    } else if (phase === "openMergeDetail") {
      keyItem.activateRequested(0)
      if (!expect(panel.detailOpen, "detail should open for the mergeable PR")) return
      phase = "waitMergeDetail"
    } else if (phase === "waitMergeDetail") {
      if (panel.detail !== null && panel.detailKey === panel.detailRequestKey) {
        if (!expect(panel.mergeReason === "", "clean PR should be mergeable")) return
        keyItem.textKey("m", 0)
        if (!expect(panel.confirmMode === "merge", "m should start merge confirmation")) return
        keyItem.textKey("d", 0)
        if (!expect(panel.deleteBranch, "d should toggle delete branch")) return
        keyItem.textKey("t", 0)
        if (!expect(panel.autoMerge, "t should toggle auto-merge")) return
        keyItem.closeRequested()
        if (!expect(panel.confirmMode === "" && panel.detailOpen, "Esc should cancel confirm, not leave detail")) return
        keyItem.deleteRequested()
        if (!expect(panel.confirmMode === "close", "x should start close confirmation")) return
        keyItem.closeRequested()
        if (!expect(panel.confirmMode === "", "Esc should cancel close confirmation")) return
        phase = "closeDetail"
      }
    } else if (phase === "closeDetail") {
      keyItem.closeRequested()
      if (!expect(!panel.detailOpen, "Esc should close the detail view")) return
      phase = "closePanel"
    } else if (phase === "closePanel") {
      keyItem.closeRequested()
      if (!expect(!panel.opened, "Esc should close the panel")) return
      console.log("QML_FLOW_OK: " + checks + " checks")
      Qt.exit(0)
    }
  }

  QtObject {
    id: fakeBar
    property color foreground: "#cdd6f4"
    property color urgent: "#f38ba8"
    property color barForeground: foreground
    property string fontFamily: Style.font.family
    property bool vertical: false
    property string position: "top"
    property var shell: null
    function run(command) {}
    function switchPanelFrom(panel, direction) { return false }
  }

  Window {
    id: window
    width: 760
    height: 760
    visible: true
    title: "PRs offscreen flow"
    color: "#1e1e2e"

    PRs.Panel {
      id: panel
      x: 24
      y: 24
      width: 700
      height: 700
      bar: fakeBar
      settings: ({
        demoMode: true,
        refreshIntervalSec: 3600,
        badge: "attention",
        notify: false,
        showLabel: true,
        groupBy: "owner",
        sortBy: "status",
        localRoot: "~/Projects"
      })
    }
  }

  Timer {
    interval: 80
    repeat: true
    running: true
    onTriggered: shellRoot.tick()
  }

  Timer {
    interval: 15000
    repeat: false
    running: true
    onTriggered: shellRoot.fail("timed out in phase " + shellRoot.phase)
  }
}
