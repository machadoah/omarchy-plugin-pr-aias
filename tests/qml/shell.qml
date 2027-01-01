import QtQuick
import QtQuick.Window
import Quickshell
import qs.Commons
import "plugin" as PRs

// Offscreen keyboard/navigation flow for the real Panel.qml. Every helper
// invocation runs in demo mode (no GitHub traffic, no credentials);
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

  function collectButtons(item, out) {
    if (!item) return
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var kid = kids[i]
      if (!kid) continue
      if (kid.visible !== false && typeof kid.text === "string"
          && kid.iconText !== undefined && kid.implicitWidth !== undefined
          && kid.width > 0 && kid.height > 0) {
        out.push(kid)
      }
      collectButtons(kid, out)
    }
  }

  function backdrop() {
    return findObject(panel.keyContent, "prMenuBackdrop")
  }

  function rowFor(section, predicate) {
    var rows = panel.rowsData
    for (var i = 0; i < rows.length; i++) {
      var row = rows[i]
      if (row.type !== "pr" || !row.pr) continue
      if (section !== "" && row.section !== section) continue
      if (!predicate || predicate(row.pr, row)) return row
    }
    return null
  }

  function checkHeaderLayout() {
    var titleRow = findObject(panel.keyContent, "prHeaderTitleRow")
    var actions = findObject(panel.keyContent, "prHeaderActions")
    var header = findObject(panel.keyContent, "prHeader")
    if (!expect(titleRow !== null && actions !== null && header !== null, "header rows should exist")) return false
    if (!expect(titleRow.parent !== actions.parent, "title and actions should be in separate rows")) return false
    if (!expect(header.spacing > 0, "header rows should be separated by spacing")) return false
    var buttons = []
    collectButtons(actions, buttons)
    if (!expect(buttons.length >= 6, "header should expose all action buttons")) return false
    var height = buttons[0].height
    var total = 0
    for (var i = 0; i < buttons.length; i++) {
      if (!expect(Math.abs(buttons[i].height - height) <= 1,
        "header action buttons should share one height")) return false
      if (!expect(Math.abs(buttons[i].width - (buttons[i].implicitWidth + actions.buttonExtra)) <= 1,
        "header action buttons should grow by internal padding")) return false
      total += buttons[i].width
    }
    if (!expect(actions.spacing >= 1 && actions.spacing <= 12,
      "header external gap should stay compact")) return false
    if (!expect(Math.abs(total + actions.spacing * (buttons.length - 1) - actions.width) <= 2,
      "header actions should fill the row with a compact gap")) return false
    return true
  }

  function checkActionFlowLayout() {
    var flow = findObject(panel.keyContent, "prDetailActions")
    if (!expect(flow !== null && flow.visible, "detail action flow should exist")) return false
    var buttons = []
    collectButtons(flow, buttons)
    if (!expect(buttons.length > 0, "detail action flow should have buttons")) return false
    var rows = {}
    for (var i = 0; i < buttons.length; i++) {
      var p = buttons[i].mapToItem(flow, 0, 0)
      var key = String(Math.round(p.y))
      if (!rows[key]) rows[key] = []
      rows[key].push({ button: buttons[i], x: p.x, y: p.y })
    }
    var keys = Object.keys(rows)
    if (!expect(keys.length > 0, "detail action rows should be grouped")) return false
    for (var k = 0; k < keys.length; k++) {
      var row = rows[keys[k]]
      var h = row[0].button.height
      var prev = -1
      var gap = -1
      for (var j = 0; j < row.length; j++) {
        var b = row[j].button
        if (!expect(Math.abs(b.height - h) <= 1,
          "detail action buttons in a row should share one height")) return false
        if (j > 0) {
          var thisGap = row[j].x - prev
          if (gap < 0) gap = thisGap
          if (!expect(thisGap >= 0 && Math.abs(thisGap - gap) <= 1,
            "detail action buttons should have an even compact gap")) return false
        }
        prev = row[j].x + b.width
      }
      if (!expect(prev <= flow.width + 1,
        "detail action row should stay inside the flow width")) return false
    }
    return true
  }

  function tick() {
    steps++
    if (!keyItem) keyItem = panel.keyContent
    if (phase === "waitList") {
      if (!panel.opened) panel.openFromHotkey()
      if (panel.data !== null && panel.rowsData.length > 0 && keyItem) {
        if (!expect(panel.rowsData.length > 0, "demo list should have rows")) return
        if (!expect(panel.selectedId !== "", "list should select a row")) return
        var authoredIssueRow = rowFor("issues", function(pr) {
          return pr.inbox === true && pr.type === "issue" && pr.kind === "authored"
        })
        if (!expect(authoredIssueRow !== null, "demo list should include authored issues")) return
        var first = panel.selectedId
        keyItem.moveRequested(0, 1)
        if (!expect(panel.selectedId !== "" && panel.rowsData.length > 1, "j should keep a row selected")) return
        keyItem.moveRequested(0, -1)
        if (!expect(panel.selectedId === first, "k should return to the first row")) return
        var issueGroup = null
        for (var gi = 0; gi < panel.rowsData.length; gi++) {
          var gr = panel.rowsData[gi]
          if (gr.type === "group" && gr.section === "issues") { issueGroup = gr; break }
        }
        if (!expect(issueGroup !== null && issueGroup.collapsible === true,
          "issues should be grouped by org with a collapsible header")) return
        panel.selectedId = issueGroup.key
        keyItem.activateRequested(0)
        if (!expect(panel.collapsedIssueGroups.indexOf(issueGroup.key) >= 0,
          "Enter on an issue group should collapse it")) return
        if (!expect(!panel.rowsData.some(function(row) {
          return row.section === "issues" && row.type === "pr" && row.group === issueGroup.group
        }), "collapsed issue group should hide its issue rows")) return
        keyItem.activateRequested(0)
        if (!expect(panel.collapsedIssueGroups.indexOf(issueGroup.key) < 0,
          "Enter again on an issue group should expand it")) return
        if (!expect(panel.rowsData.some(function(row) {
          return row.section === "issues" && row.type === "pr" && row.group === issueGroup.group
        }), "expanded issue group should show its issue rows again")) return
        var authoredSettingIndex = panel.settingsItems().indexOf("showAuthoredIssues")
        if (!expect(authoredSettingIndex >= 0, "settings should expose showAuthoredIssues")) return
        panel.activateSettings(authoredSettingIndex)
        if (!expect(panel.settings.showAuthoredIssues === false
          && !panel.rowsData.some(function(row) { return row.section === "issues" }),
          "turning off showAuthoredIssues should hide the issues section")) return
        panel.activateSettings(authoredSettingIndex)
        if (!expect(panel.settings.showAuthoredIssues === true, "showAuthoredIssues should toggle back on")) return
        panel.selectedId = first
        phase = "layoutHeader"
      }
    } else if (phase === "layoutHeader") {
      if (!checkHeaderLayout()) return
      if (!expect(panel.settingsItems().indexOf("demoScenario") >= 0,
        "demo mode settings should expose the demo scenario selector")) return
      phase = "filterClickOutside"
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
      var target = ""
      var rows = panel.rowsData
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
        if (!expect(checkActionFlowLayout(), "detail action layout should be justified")) return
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
      phase = "selectReviewDetail"
    } else if (phase === "selectReviewDetail") {
      var reviewRow = rowFor("review", function(pr) { return pr.number === 202 })
      if (!expect(reviewRow !== null, "demo should include the threaded review request")) return
      panel.selectedId = reviewRow.key
      phase = "openReviewDetail"
    } else if (phase === "openReviewDetail") {
      keyItem.activateRequested(0)
      if (!expect(panel.detailOpen, "detail should open for the threaded PR")) return
      phase = "waitReviewDetail"
    } else if (phase === "waitReviewDetail") {
      if (panel.detail !== null && panel.detailKey === panel.detailRequestKey) {
        if (!expect(panel.detail.threads.length > 0, "threaded demo PR should have review threads")) return
        if (!expect(panel.detail.reviewDetails.length > 0, "detail should expose review details")) return
        panel.threadCursor = 0
        keyItem.textKey("s", 0)
        if (!expect(panel.confirmMode === "resolve-thread", "s should start thread resolve confirmation")) return
        keyItem.closeRequested()
        if (!expect(panel.confirmMode === "", "Esc should cancel thread confirmation")) return
        keyItem.textKey("y", 0)
        if (!expect(panel.composeMode === "reply-thread", "y should open reply composer")) return
        keyItem.closeRequested()
        if (!expect(panel.composeMode === "", "Esc should cancel reply composer")) return
        keyItem.textKey("C", 0)
        if (!expect(panel.composeMode === "comment", "C should open comment composer")) return
        panel.composeText = "Draft comment"
        keyItem.closeRequested()
        if (!expect(panel.composeMode === "", "Esc should cancel comment composer")) return
        keyItem.textKey("T", 0)
        if (!expect(panel.composeMode === "edit-title" && panel.composeText === panel.detail.title,
          "T should edit the title")) return
        keyItem.closeRequested()
        keyItem.textKey("B", 0)
        if (!expect(panel.composeMode === "edit-body", "B should edit the body")) return
        keyItem.closeRequested()
        keyItem.textKey("E", 0)
        if (!expect(panel.composeMode === "manage" && panel.manageKind === "label",
          "E should open metadata manager")) return
        panel.setManageKind("assignee")
        if (!expect(panel.manageKind === "assignee", "manage kind should switch")) return
        keyItem.closeRequested()
        var threadEye = findObject(panel.keyContent, "prThreadViewButton")
        if (!expect(threadEye !== null, "thread section should expose the eye button")) return
        var threadSectionFlow = findObject(panel.keyContent, "prThreadSectionActions")
        var threadSectionButtons = []
        collectButtons(threadSectionFlow, threadSectionButtons)
        if (!expect(threadSectionButtons.length === 3,
          "thread section should expose resolve, reply and eye buttons")) return
        var threadButtonHeight = threadSectionButtons[0].height
        for (var tbi = 1; tbi < threadSectionButtons.length; tbi++) {
          if (!expect(Math.abs(threadSectionButtons[tbi].height - threadButtonHeight) <= 1,
            "thread action buttons including the eye button should share one height")) return
        }
        keyItem.textKey("v", 0)
        if (!expect(panel.threadDetailOpen, "v should open the full thread overlay")) return
        phase = "waitThreadDetail"
      }
    } else if (phase === "waitThreadDetail") {
      if (panel.threadDetail === null) return
      if (!expect(panel.threadDetail.comments.length >= 2,
        "full thread should expose all comments")) return
      if (!expect(panel.threadDetail.hunk.length > 0,
        "full thread should expose code context lines")) return
      var threadOverlay = findObject(panel.keyContent, "prThreadOverlay")
      var threadCard = findObject(panel.keyContent, "prThreadCard")
      var threadHunk = findObject(panel.keyContent, "prThreadHunk")
      if (!expect(threadOverlay !== null && threadOverlay.visible && threadCard !== null,
        "full thread overlay should be visible")) return
      if (!expect(threadHunk !== null && threadHunk.visible,
        "full thread overlay should show the code context")) return
      if (!expect(findObject(panel.keyContent, "prThreadComment_0") !== null
        && findObject(panel.keyContent, "prThreadComment_1") !== null,
        "full thread overlay should render every comment card")) return
      keyItem.closeRequested()
      if (!expect(!panel.threadDetailOpen && panel.detailOpen,
        "Esc should close the thread overlay and return to the PR detail")) return
      keyItem.textKey("v", 0)
      if (!expect(panel.threadDetailOpen, "v should reopen the full thread overlay")) return
      keyItem.textKey("s", 0)
      if (!expect(!panel.threadDetailOpen && panel.confirmMode === "resolve-thread",
        "s in the thread overlay should start resolve confirmation")) return
      keyItem.closeRequested()
      if (!expect(panel.confirmMode === "", "Esc should cancel the thread action confirmation")) return
      keyItem.textKey("I", 0)
      if (!expect(panel.fileDiffOpen && panel.fileDiffPath !== "",
        "I should open the file diff overlay for the selected file")) return
      phase = "waitFileDiff"
    } else if (phase === "waitFileDiff") {
      if (panel.fileDiff === null) return
      if (!expect(panel.fileDiff.lines.length > 0, "file diff should expose lines")) return
      if (!expect(panel.fileDiffLineCommentable(panel.fileDiffCursor),
        "file diff cursor should start on a commentable line")) return
      var firstLine = panel.fileDiffCursor
      keyItem.moveRequested(0, 1)
      if (!expect(panel.fileDiffCursor > firstLine, "j should move to the next diff line")) return
      var secondLine = panel.fileDiffCursor
      keyItem.textKey("J", 0)
      keyItem.textKey("J", 0)
      if (!expect(panel.fileDiffCursor > secondLine && panel.fileDiffAnchor === secondLine,
        "J should extend the diff selection while keeping the anchor")) return
      keyItem.activateRequested(0)
      if (!expect(panel.fileComposeOpen, "Enter on a diff line should open the inline composer")) return
      if (!expect(panel.selectedFileDiffRange().multi === true,
        "extended selection should produce a multi-line range")) return
      panel.fileComposeText = "Inline note"
      if (!expect(panel.fileComposeText === "Inline note", "inline comment text should be editable")) return
      keyItem.closeRequested()
      if (!expect(!panel.fileComposeOpen && panel.fileDiffOpen,
        "Esc should cancel the inline composer but keep the file diff open")) return
      keyItem.closeRequested()
      if (!expect(!panel.fileDiffOpen, "Esc should close the file diff overlay")) return
      if (!expect(panel.detailOpen, "closing the file diff should return to the PR detail")) return
      panel.startCompose("dismiss-review")
      if (!expect(panel.composeMode === "dismiss-review" && panel.composeTargetReviewId !== "",
        "dismiss review composer should target a review")) return
      keyItem.closeRequested()
      panel.startCompose("approve-comment")
      if (!expect(panel.composeMode === "approve-comment", "approve with comment composer should open")) return
      keyItem.closeRequested()
      if (!expect(panel.composeMode === "", "Esc should cancel approval composer")) return
      panel.detail.local = {
        configured: true, root: "/tmp", checkout: "/tmp/demo-checkout",
        dirty: false, worktree: "/tmp/demo-worktree", worktreeExists: false
      }
      keyItem.textKey("l", 0)
      if (!expect(panel.confirmMode === "local-open", "l should confirm local open")) return
      keyItem.closeRequested()
      keyItem.textKey("L", 0)
      if (!expect(panel.confirmMode === "local-checkout", "L should confirm local checkout")) return
      keyItem.closeRequested()
      keyItem.textKey("w", 0)
      if (!expect(panel.confirmMode === "local-worktree", "w should confirm worktree creation")) return
      keyItem.closeRequested()
      phase = "closeReviewDetail"
    } else if (phase === "closeReviewDetail") {
      keyItem.closeRequested()
      if (!expect(!panel.detailOpen, "Esc should close the threaded detail")) return
      phase = "selectIssue"
    } else if (phase === "selectIssue") {
      var issueRow = rowFor("assigned", function(pr) { return pr.inbox === true && pr.type === "issue" })
      if (!expect(issueRow !== null, "demo should include an assigned issue")) return
      panel.selectedId = issueRow.key
      phase = "openIssue"
    } else if (phase === "openIssue") {
      keyItem.activateRequested(0)
      if (!expect(panel.issueOpen, "Enter on an issue should open the issue detail")) return
      phase = "waitIssue"
    } else if (phase === "waitIssue") {
      if (panel.issueDetail !== null && panel.issueKey !== "") {
        if (!expect(panel.issueDetail.labels.length > 0, "issue detail should expose labels")) return
        if (!expect(panel.issueDetail.comments.length > 0, "issue detail should expose comments")) return
        if (!expect(panel.issueDetail.availableLabels.length > 0,
          "issue detail should expose label picker options")) return
        if (!expect(panel.issueDetail.availableAssignees.length > 0,
          "issue detail should expose assignee picker options")) return
        if (!expect(panel.issueDetail.timeline.length > 0,
          "issue detail should expose timeline events")) return
        keyItem.textKey("c", 0)
        if (!expect(panel.issueComposeMode === "issue-comment", "c should open issue comment composer")) return
        panel.issueComposeMode = ""
        panel.issueComposeText = ""
        panel.startIssueCompose("issue-add-label")
        if (!expect(panel.issueComposeMode === "issue-add-label", "label picker composer should open")) return
        keyItem.setIssueComposeText("bug")
        if (!expect(panel.issueComposeText === "bug", "label picker should fill the input")) return
        panel.issueComposeMode = ""
        panel.issueComposeText = ""
        panel.startIssueConfirm("issue-close")
        if (!expect(panel.confirmMode === "issue-close", "issue close confirmation should open")) return
        keyItem.closeRequested()
        panel.startIssueConfirm("issue-remove-label", "cleanup")
        if (!expect(panel.confirmMode === "issue-remove-label", "issue label removal confirmation should open")) return
        keyItem.closeRequested()
        phase = "closeIssue"
      }
    } else if (phase === "closeIssue") {
      keyItem.closeRequested()
      if (!expect(!panel.issueOpen, "Esc should close the issue detail")) return
      phase = "inboxFlow"
    } else if (phase === "inboxFlow") {
      var notifRow = rowFor("notifications", function(pr) { return pr.kind === "notification" })
      if (!expect(notifRow !== null, "demo should include an unread notification")) return
      panel.selectedId = notifRow.key
      keyItem.textKey("m", 0)
      if (!expect(panel.confirmMode === "mark-read", "m should confirm mark-read")) return
      keyItem.closeRequested()
      keyItem.textKey("U", 0)
      if (!expect(panel.confirmMode === "unsubscribe-thread", "U should confirm unsubscribe")) return
      keyItem.closeRequested()
      keyItem.textKey("b", 0)
      if (!expect(panel.confirmMode === "unsubscribe-all", "b should confirm bulk unsubscribe")) return
      keyItem.closeRequested()
      var beforeCount = panel.data.inbox.notifications.length
      panel.selectedId = notifRow.key
      panel.startMarkReadConfirm()
      panel.pendingInboxThreadId = String(notifRow.pr.threadId)
      panel.actionKind = "mark-read"
      panel.handleAction("{\"ok\":true}")
      if (!expect(panel.data.inbox.notifications.length === beforeCount - 1,
        "mark-read should remove the notification locally")) return
      if (!expect(panel.undoAvailable, "mark-read should offer undo")) return
      panel.actionKind = "undo-read"
      panel.handleAction("{\"ok\":true}")
      if (!expect(panel.data.inbox.notifications.length === beforeCount,
        "undo should restore the notification locally")) return
      keyItem.textKey("y", 0)
      if (!expect(panel.inboxReasonFilter !== "", "y should cycle the inbox reason filter")) return
      panel.inboxReasonFilter = ""
      keyItem.textKey("t", 0)
      if (!expect(panel.inboxTypeFilter !== "", "t should cycle the inbox type filter")) return
      panel.inboxTypeFilter = ""
      keyItem.textKey("/", 0)
      if (!expect(panel.searchEditing, "/ should open search")) return
      panel.clearSearch()
      if (!expect(!panel.searchEditing && panel.searchQuery === "", "clearSearch should reset search")) return
      phase = "extrasFlow"
    } else if (phase === "extrasFlow") {
      if (panel.extras === null) return
      var actionRow = rowFor("actions", function(pr) { return pr.action === true && pr.actionState === "failing" })
      var runningRow = rowFor("actions", function(pr) { return pr.action === true && pr.actionState === "running" })
      if (!expect(actionRow !== null && runningRow !== null, "extras should add action rows")) return
      if (!expect(rowFor("alerts", function(pr) { return pr.alert === true }) !== null,
        "extras should add alert rows")) return
      panel.selectedId = actionRow.key
      keyItem.textKey("A", 0)
      if (!expect(panel.confirmMode === "action-rerun", "A should confirm action rerun")) return
      keyItem.closeRequested()
      panel.selectedId = runningRow.key
      keyItem.deleteRequested()
      if (!expect(panel.confirmMode === "action-cancel", "x should confirm action cancel")) return
      keyItem.closeRequested()
      panel.selectedId = actionRow.key
      keyItem.activateRequested(0)
      if (!expect(panel.resourceOpen && panel.resourceKind === "action",
        "Enter on an action row should open the action detail overlay")) return
      phase = "waitActionDetail"
    } else if (phase === "waitActionDetail") {
      if (panel.actionDetail === null) return
      if (!expect(panel.actionDetail.jobs.length > 0, "action detail should list jobs")) return
      keyItem.textKey("f", 0)
      if (!expect(panel.confirmMode === "action-rerun" && panel.pendingActionFailed === true,
        "f should confirm rerun of failed jobs")) return
      keyItem.closeRequested()
      if (!expect(panel.confirmMode === "" && panel.resourceOpen,
        "Esc should cancel rerun confirm but keep the action overlay")) return
      keyItem.closeRequested()
      if (!expect(!panel.resourceOpen, "Esc should close the action overlay")) return
      var alertRow = rowFor("alerts", function(pr) { return pr.alert === true })
      panel.selectedId = alertRow.key
      keyItem.activateRequested(0)
      if (!expect(panel.resourceOpen && panel.resourceKind === "alert",
        "Enter on an alert row should open the alert overlay")) return
      keyItem.textKey("d", 0)
      if (!expect(panel.confirmMode === "alert-dismiss", "d should confirm alert dismiss")) return
      keyItem.closeRequested()
      if (!expect(panel.confirmMode === "" && panel.resourceOpen,
        "Esc should cancel alert confirm but keep the alert overlay")) return
      keyItem.closeRequested()
      if (!expect(!panel.resourceOpen, "Esc should close the alert overlay")) return
      keyItem.textKey("v", 0)
      if (!expect(panel.insightsOpen, "v should open insights")) return
      var insightsCard = findObject(panel.keyContent, "prInsightsCard")
      if (!expect(insightsCard !== null && insightsCard.visible, "insights card should be visible")) return
      panel.insightsRepoQuery = "acme"
      if (!expect(panel.filteredExtraRepos.length > 0 && panel.filteredExtraRepos.length <= panel.extras.repos.length,
        "insights repository filter should filter repos")) return
      panel.insightsRepoQuery = ""
      panel.insightsSelectedDay = panel.contributionDays[0].date
      if (!expect(panel.selectedContributionDay !== null && panel.selectedContributionDay.date === panel.contributionDays[0].date,
        "clicking a heatmap day should select it")) return
      keyItem.textKey("v", 0)
      if (!expect(!panel.insightsOpen, "v should close insights")) return
      phase = "docketFlow"
    } else if (phase === "docketFlow") {
      var mineRow = rowFor("mine", function(pr) { return pr.inbox !== true && pr.recent !== true })
      if (!expect(mineRow !== null, "demo should include an authored PR")) return
      panel.selectedId = mineRow.key
      var rowsBefore = panel.rowsData.length
      panel.actionKind = "docket-drain"
      panel.handleAction("{\"ok\":true}")
      if (!expect(panel.rowsData.length < rowsBefore, "docket drain should hide the selected PR locally")) return
      panel.actionKind = "docket-undrain"
      panel.handleAction("{\"ok\":true}")
      if (!expect(panel.opened, "panel should stay open after docket actions")) return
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
    title: "PRaias offscreen flow"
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
    interval: 30000
    repeat: false
    running: true
    onTriggered: shellRoot.fail("timed out in phase " + shellRoot.phase)
  }
}
