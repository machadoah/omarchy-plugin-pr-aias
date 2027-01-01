import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// PRaias panel: bar data, keyboard-driven list, on-demand PR detail and
// confirm-first merge / close / approve actions. All GitHub traffic goes
// through bin/prs-helper using the user's existing gh CLI login.
Panel {
  id: root
  moduleName: "io.github.machadoah.omarchy-plugin-pr-aias"
  ipcTarget: "io.github.machadoah.omarchy-plugin-pr-aias"
  manageIpc: false
  LayoutMirroring.enabled: Commons.I18n.rightToLeft

  // Wraps a list of buttons into rows and spreads each row across the full
  // width by growing the buttons themselves, keeping a normal gap between
  // them and a single height per row.
  component JustifiedButtonFlow: Item {
    id: flow
    property real spacing: Style.space(6)
    default property alias content: holder.children
    implicitHeight: 0
    height: implicitHeight

    function scheduleRelayout() {
      Qt.callLater(flow.relayout)
    }

    function relayout() {
      if (flow.width <= 0) return
      var kids = holder.children
      var items = []
      for (var i = 0; i < kids.length; i++) {
        var kid = kids[i]
        if (kid && kid.visible !== false && kid.implicitWidth !== undefined) items.push(kid)
      }
      if (items.length === 0) {
        flow.implicitHeight = 0
        return
      }
      var rows = []
      var row = []
      var rowWidth = 0
      for (var j = 0; j < items.length; j++) {
        var item = items[j]
        var natural = item.implicitWidth
        var needed = row.length === 0 ? natural : rowWidth + flow.spacing + natural
        if (row.length > 0 && needed > flow.width) {
          rows.push({ items: row, width: rowWidth })
          row = []
          rowWidth = natural
        } else {
          rowWidth = needed
        }
        row.push(item)
      }
      if (row.length > 0) rows.push({ items: row, width: rowWidth })

      var y = 0
      for (var r = 0; r < rows.length; r++) {
        var rowItems = rows[r].items
        var extra = Math.max(0, (flow.width - rows[r].width) / rowItems.length)
        var rowHeight = 0
        for (var h = 0; h < rowItems.length; h++)
          rowHeight = Math.max(rowHeight, rowItems[h].implicitHeight)
        var x = 0
        for (var k = 0; k < rowItems.length; k++) {
          var button = rowItems[k]
          button.width = button.implicitWidth + extra
          button.height = rowHeight
          button.x = x
          button.y = y
          x += button.width + flow.spacing
        }
        y += rowHeight
        if (r < rows.length - 1) y += flow.spacing
      }
      flow.implicitHeight = y
    }

    onWidthChanged: scheduleRelayout()
    Component.onCompleted: {
      var kids = holder.children
      for (var i = 0; i < kids.length; i++) {
        var kid = kids[i]
        if (!kid || kid.implicitWidth === undefined) continue
        kid.visibleChanged.connect(scheduleRelayout)
        kid.implicitWidthChanged.connect(scheduleRelayout)
        kid.implicitHeightChanged.connect(scheduleRelayout)
      }
      relayout()
    }

    Item {
      id: holder
      anchors.fill: parent
    }
  }

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  // Exposes the lazily loaded PanelKeyCatcher for focus routing and offscreen
  // keyboard-flow tests.
  readonly property Item keyContent: panel ? panel.loadedContent : null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string helperPath: decodeURIComponent(Qt.resolvedUrl("bin/prs-helper").toString().replace(/^file:\/\//, ""))
  readonly property color contentForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent
  readonly property color dimForeground: Util.alpha(contentForeground, 0.62)

  // ---- Settings (shell.json / manifest schema) ---------------------------

  function settingBool(name, fallback) {
    var value = setting(name, fallback)
    if (typeof value === "boolean") return value
    var text = String(value).toLowerCase()
    if (text === "true" || text === "1" || text === "on") return true
    if (text === "false" || text === "0" || text === "off") return false
    return fallback
  }

  function settingInt(name, fallback) {
    var value = Number(setting(name, fallback))
    return isFinite(value) ? Math.round(value) : fallback
  }

  readonly property int refreshSeconds: Math.max(30, Math.min(3600, settingInt("refreshIntervalSec", 120)))
  readonly property int maxItems: Math.max(10, Math.min(300, settingInt("maxItems", 50)))
  readonly property int docketDueHours: Math.max(1, Math.min(720, settingInt("docketDueHours", 24)))
  readonly property string badgeMode: String(setting("badge", "attention") || "attention")
  readonly property bool countDrafts: settingBool("countDrafts", false)
  readonly property bool showLabel: settingBool("showLabel", true)
  readonly property bool notifyEnabled: settingBool("notify", true)
  readonly property bool notifyReviewRequests: settingBool("notifyReviewRequests", true)
  readonly property bool notifyFailures: settingBool("notifyFailures", true)
  readonly property bool notifyReady: settingBool("notifyReady", true)
  readonly property string openMode: String(setting("openLinks", "browser")) === "webapp" ? "webapp" : "browser"
  readonly property string authoredQuerySetting: String(setting("authoredQuery", "") || "").trim()
  readonly property string reviewQuerySetting: String(setting("reviewQuery", "") || "").trim()
  readonly property string platformSetting: String(setting("platform", "github") || "") === "gitlab" ? "gitlab" : "github"
  readonly property string hostSetting: {
    var platform = root.platformSetting
    var fallback = platform === "gitlab" ? "gitlab.com" : "github.com"
    var raw = String(setting("host", "") || "")
    var host = raw === "" ? fallback : Model.validHost(raw)
    if (platform === "gitlab" && (host === "" || host === "github.com")) host = "gitlab.com"
    if (platform === "github" && (host === "" || host === "gitlab.com")) host = "github.com"
    return host !== "" ? host : fallback
  }
  readonly property string accountSetting: String(setting("account", "") || "").trim()
  readonly property string localRootSetting: String(setting("localRoot", "~/Projects") || "~/Projects").trim()
  readonly property string localEditorSetting: String(setting("localEditor", "omarchy-launch-editor") || "omarchy-launch-editor").trim()
  readonly property string agentFormatSetting: String(setting("agentReportFormat", "markdown") || "markdown") === "json" ? "json" : "markdown"
  readonly property var availableAccounts: data && Array.isArray(data.accounts) ? data.accounts : []
  readonly property var hiddenRules: Model.parseRuleList(setting("hidden", []))
  readonly property var focusRules: Model.parseRuleList(setting("focusOwners", []))
  readonly property bool focusMode: settingBool("focusMode", false)
  readonly property bool demoMode: settingBool("demoMode", false)
  readonly property string demoScenarioSetting: {
    var value = String(setting("demoScenario", "default") || "default")
    var options = ["default", "large-pr", "large-inbox", "enterprise", "stress"]
    return options.indexOf(value) >= 0 ? value : "default"
  }
  readonly property bool pinned: settingBool("pinPanel", false)

  // ---- State -------------------------------------------------------------

  property var data: null
  property var extras: null
  property bool extrasLoading: false
  property bool insightsOpen: false
  property string insightsRepoQuery: ""
  property string insightsSelectedDay: ""
  readonly property var contributionDays: {
    if (!extras || !extras.contributions || !extras.contributions.weeks) return []
    var out = []
    var weeks = extras.contributions.weeks
    for (var i = 0; i < weeks.length; i++) {
      var days = weeks[i].days || []
      for (var j = 0; j < days.length; j++) out.push(days[j])
    }
    return out.slice(-14)
  }
  readonly property var filteredExtraRepos: {
    if (!extras || !extras.repos) return []
    var query = root.insightsRepoQuery.trim().toLowerCase()
    if (query === "") return extras.repos
    return extras.repos.filter(function(repo) {
      return String(repo.repo || "").toLowerCase().indexOf(query) >= 0
    })
  }
  readonly property var selectedContributionDay: {
    if (root.contributionDays.length === 0) return null
    var wanted = root.insightsSelectedDay
    if (wanted === "") return root.contributionDays[root.contributionDays.length - 1]
    for (var i = 0; i < root.contributionDays.length; i++) {
      if (root.contributionDays[i].date === wanted) return root.contributionDays[i]
    }
    return root.contributionDays[root.contributionDays.length - 1]
  }
  property string sortMode: "status"
  property string groupBy: "owner"
  property string searchQuery: ""
  property bool searchEditing: false
  property string filterKey: "all"
  property string inboxReasonFilter: ""
  property string inboxTypeFilter: ""
  property bool filterOpen: false
  property int filterCursor: 0
  property bool settingsOpen: false
  property int settingsCursor: 0
  property string selectedId: ""
  property bool detailOpen: false
  property bool threadDetailOpen: false
  property var threadDetail: null
  property bool threadDetailLoading: false
  property string threadDetailError: ""
  property bool resourceOpen: false
  property string resourceKind: ""
  property var resourcePr: null
  property var actionDetail: null
  property bool actionDetailLoading: false
  property string actionDetailError: ""
  property bool fileDiffOpen: false
  property string fileDiffPath: ""
  property var fileDiff: null
  property bool fileDiffLoading: false
  property string fileDiffError: ""
  property int fileDiffCursor: 0
  property int fileDiffAnchor: 0
  property bool fileComposeOpen: false
  property string fileComposeText: ""
  property bool issueOpen: false
  property string issueKey: ""
  property var issueDetail: null
  property bool issueLoading: false
  property string issueError: ""
  property string issueComposeMode: ""
  property string issueComposeText: ""
  property bool detailLoading: false
  property string detailKey: ""
  property string detailRequestKey: ""
  property bool detailPending: false
  property var detail: null
  property string detailError: ""
  property string errorCode: ""
  property string errorDetail: ""
  property string retryAt: ""
  property int retrySeconds: 0
  property bool loading: false
  property bool refreshPending: false
  property double lastSuccessMs: 0
  property double lastAttemptMs: 0
  property string toast: ""
  property bool toastError: false
  property string confirmMode: ""
  property string confirmValue: ""
  property string composeMode: ""
  property string composeText: ""
  property string manageKind: "label"
  property int inlineFileIndex: 0
  property int composeInlineLine: 1
  property string composeTargetReviewId: ""
  property bool composeEditing: false
  property bool autoMerge: false
  property int methodIndex: 0
  property bool deleteBranch: false
  property int threadCursor: 0
  property var undoItems: []
  property string undoThreadId: ""
  property bool undoAvailable: false
  property string pendingInboxThreadId: ""
  property string pendingActionRepo: ""
  property int pendingActionRunId: 0
  property bool pendingActionFailed: false
  property string replyThreadId: ""
  property string replyThreadPath: ""
  property int replyThreadLine: 0
  property bool actionRunning: false
  property string actionKind: ""

  readonly property var rawAuthored: data && data.authored ? data.authored : []
  readonly property var rawReviews: data && data.reviewRequests ? data.reviewRequests : []
  readonly property var rawInbox: data && data.inbox
    ? data.inbox
    : { notifications: [], mentions: [], assigned: [], warning: "" }
  readonly property var rawRecent: data && Array.isArray(data.recent) ? data.recent : []
  readonly property var filterOptions: Model.filterOptions(data)
  readonly property string filterLabel: {
    var options = root.filterOptions
    for (var i = 0; i < options.length; i++) {
      if (options[i].key === root.filterKey) {
        return options[i].labelKey ? strings.t(options[i].labelKey) : options[i].label
      }
    }
    return root.filterKey === "all" ? strings.t("filter.all") : root.filterKey
  }
  readonly property var ownerAuthored: Model.filterByOwner(rawAuthored, filterKey)
  readonly property var ownerReviews: Model.filterByOwner(rawReviews, filterKey)
  readonly property var scopedAuthored: Model.filterVisible(ownerAuthored, {
    hidden: hiddenRules,
    focusMode: focusMode,
    focusOwners: focusRules
  })
  readonly property var scopedReviews: Model.filterVisible(ownerReviews, {
    hidden: hiddenRules,
    focusMode: focusMode,
    focusOwners: focusRules
  })
  readonly property var inboxFilterOptions: ({
    reason: inboxReasonFilter,
    type: inboxTypeFilter
  })
  readonly property var scopedNotifications: Model.filterVisible(
    Model.filterInbox(Model.filterByOwner(rawInbox.notifications || [], filterKey), inboxFilterOptions),
    { hidden: hiddenRules, focusMode: focusMode, focusOwners: focusRules }
  )
  readonly property var scopedMentions: Model.filterVisible(
    Model.filterInbox(Model.filterByOwner(rawInbox.mentions || [], filterKey), inboxFilterOptions),
    { hidden: hiddenRules, focusMode: focusMode, focusOwners: focusRules }
  )
  readonly property var scopedAssigned: Model.filterVisible(
    Model.filterInbox(Model.filterByOwner(rawInbox.assigned || [], filterKey), inboxFilterOptions),
    { hidden: hiddenRules, focusMode: focusMode, focusOwners: focusRules }
  )
  readonly property var scopedRecent: Model.filterVisible(
    Model.filterByOwner(rawRecent, filterKey),
    { hidden: hiddenRules, focusMode: focusMode, focusOwners: focusRules }
  )
  readonly property var recentSummary: Model.recentSummary(scopedRecent, { now: Date.now() })
  readonly property int overdueCount: Model.docketOverdueCount(filteredReviews, {
    now: Date.now(),
    dueHours: docketDueHours
  })
  readonly property int snoozedCount: data ? Math.max(0, Number(data.snoozedCount) || 0) : 0
  readonly property var scopedInbox: {
    return {
      notifications: scopedNotifications,
      mentions: scopedMentions,
      assigned: scopedAssigned
    }
  }
  readonly property var filteredAuthored: Model.filterByQuery(scopedAuthored, searchQuery)
  readonly property var filteredReviews: Model.filterByQuery(scopedReviews, searchQuery)
  readonly property var filteredNotifications: Model.filterByQuery(scopedNotifications, searchQuery)
  readonly property var filteredMentions: Model.filterByQuery(scopedMentions, searchQuery)
  readonly property var filteredAssigned: Model.filterByQuery(scopedAssigned, searchQuery)
  readonly property var filteredRecent: Model.filterByQuery(scopedRecent, searchQuery)
  readonly property var authoredSorted: Model.sortPrs(filteredAuthored, sortMode)
  readonly property var reviewsSorted: Model.sortPrs(filteredReviews, sortMode)
  readonly property var notificationsSorted: Model.sortPrs(filteredNotifications, sortMode)
  readonly property var mentionsSorted: Model.sortPrs(filteredMentions, sortMode)
  readonly property var assignedSorted: Model.sortPrs(filteredAssigned, sortMode)
  readonly property var recentSorted: Model.filterRecent(filteredRecent, {
    now: Date.now(),
    windowHours: Model.RECENT_WINDOW_HOURS,
    maxItems: Model.RECENT_MAX_ITEMS
  })
  readonly property var rowsData: Model.buildRows(authoredSorted, reviewsSorted, {
    groupBy: groupBy,
    recent: recentSorted,
    inbox: {
      notifications: notificationsSorted,
      mentions: mentionsSorted,
      assigned: assignedSorted
    },
    extras: {
      actions: extras && extras.actions ? Model.filterByQuery(extras.actions.items, searchQuery) : [],
      alerts: extras && extras.alerts ? Model.filterByQuery(extras.alerts.items, searchQuery) : []
    }
  })
  readonly property var summary: Model.summary(
    { authored: scopedAuthored, reviewRequests: scopedReviews, inbox: scopedInbox },
    { badge: badgeMode, countDrafts: countDrafts }
  )
  readonly property bool scopeRestricted: filterKey !== "all"
    || (focusMode && focusRules.length > 0)
    || hiddenRules.length > 0
  readonly property var selectedPr: Model.findPr(rowsData, detailOpen ? detailKey : selectedId)
  readonly property var focusMenuOptions: {
    var out = []
    var options = root.filterOptions
    for (var i = 0; i < options.length; i++) {
      if (options[i].key !== "all") out.push(options[i])
    }
    return out
  }

  readonly property string barIcon: "󰓂"
  readonly property string barCountText: {
    if (!showLabel) return ""
    if (!summary || summary.count <= 0) return ""
    return String(Commons.I18n.formatNumber(summary.count))
  }
  readonly property bool barActive: summary.active
  readonly property string barTooltip: {
    if (errorCode !== "" && !data) return "PRaias · " + strings.t("error." + errorCode)
    if (!data) return loading ? strings.t("bar.loading") : strings.t("app.tooltip")
    var parts = []
    var s = root.summary
    if (s.failing > 0) parts.push(strings.t("bar.failing").arg(Commons.I18n.formatNumber(s.failing)))
    if (s.reviewCount > 0) parts.push(strings.t("bar.review").arg(Commons.I18n.formatNumber(s.reviewCount)))
    if (s.notificationsCount > 0) parts.push(strings.t("bar.unread").arg(Commons.I18n.formatNumber(s.notificationsCount)))
    if (s.running > 0) parts.push(strings.t("bar.running").arg(Commons.I18n.formatNumber(s.running)))
    if (parts.length === 0) parts.push(strings.t("bar.idle"))
    var line = "PRaias · "
    var prefix = []
    if (root.filterKey !== "all") prefix.push(strings.t("filter.button").arg(root.filterLabel))
    if (root.focusMode) prefix.push(strings.t("focus.badge"))
    if (prefix.length > 0) line += prefix.join(" · ") + " · "
    line += parts.join(" · ")
    if (root.recentSummary && root.recentSummary.todayTotal > 0) {
      line += " · " + strings.t("recent.summary")
        .arg(Commons.I18n.formatNumber(root.recentSummary.todayMerged))
        .arg(Commons.I18n.formatNumber(root.recentSummary.todayClosed))
    }
    if (root.errorCode !== "") line += " · " + strings.t("error." + root.errorCode)
    return line
  }
  readonly property string rateLimitText: {
    var r = root.data && root.data.rateLimit ? root.data.rateLimit : null
    if (!r || !(r.limit > 0)) return ""
    var text = strings.t("rate.budget")
      .arg(Commons.I18n.formatNumber(r.remaining))
      .arg(Commons.I18n.formatNumber(r.limit))
    if (r.resetAt) {
      var parsed = new Date(r.resetAt)
      if (!isNaN(parsed.getTime())) {
        var locale = Qt.locale(Commons.I18n.formatLocale)
        text += " · " + strings.t("rate.reset").arg(parsed.toLocaleString(locale, "HH:mm"))
      }
    }
    return text
  }
  readonly property string queryFooterText: {
    if (root.authoredQuerySetting === "" && root.reviewQuerySetting === "") return ""
    var parts = []
    if (root.authoredQuerySetting !== "") parts.push(strings.t("query.authored").arg(root.authoredQuerySetting))
    if (root.reviewQuerySetting !== "") parts.push(strings.t("query.review").arg(root.reviewQuerySetting))
    return parts.join(" · ")
  }
  readonly property string footerMetaText: {
    var parts = []
    if (root.rateLimitText !== "") parts.push(root.rateLimitText)
    parts.push(strings.t("group.button").arg(strings.t("group." + root.groupBy)))
    if (root.demoMode) {
      var demoLabel = strings.t("demo.badge")
      if (root.demoScenarioSetting !== "default") demoLabel += " · " + strings.t("demo.scenario." + root.demoScenarioSetting)
      parts.push(demoLabel)
    }
    if (root.focusMode || root.focusRules.length > 0 || root.hiddenRules.length > 0) {
      parts.push(strings.t("focus.meta")
        .arg(root.focusMode ? strings.t("focus.on") : strings.t("focus.off"))
        .arg(Commons.I18n.formatNumber(root.focusRules.length))
        .arg(Commons.I18n.formatNumber(root.hiddenRules.length)))
    }
    if (root.data && root.data.queryWarning === "invalid_query") parts.push(strings.t("query.invalid"))
    if (root.recentSummary && root.recentSummary.todayTotal > 0) {
      parts.push(strings.t("recent.summary")
        .arg(Commons.I18n.formatNumber(root.recentSummary.todayMerged))
        .arg(Commons.I18n.formatNumber(root.recentSummary.todayClosed)))
    }
    if (root.overdueCount > 0) {
      parts.push(strings.t("docket.overdue_count").arg(Commons.I18n.formatNumber(root.overdueCount)))
    }
    if (root.snoozedCount > 0) {
      parts.push(strings.t("docket.snoozed_count").arg(Commons.I18n.formatNumber(root.snoozedCount))
        + " · " + strings.t("docket.restore_hint"))
    }
    if (root.rawInbox && root.rawInbox.warning) {
      parts.push(strings.t("inbox.warning").arg(strings.t("error." + root.rawInbox.warning)))
    }
    if (root.inboxReasonFilter !== "" || root.inboxTypeFilter !== "") {
      var inboxParts = []
      if (root.inboxReasonFilter !== "") inboxParts.push("reason=" + root.inboxReasonFilter)
      if (root.inboxTypeFilter !== "") inboxParts.push("type=" + root.inboxTypeFilter)
      parts.push(strings.t("inbox.filter").arg(inboxParts.join(" · ")))
    }
    if (root.extras) {
      if (root.extras.actions && root.extras.actions.items.length > 0) {
        parts.push(strings.t("actions.footer").arg(Commons.I18n.formatNumber(root.extras.actions.items.length)))
      }
      if (root.extras.alerts && root.extras.alerts.total > 0) {
        parts.push(strings.t("alerts.footer").arg(Commons.I18n.formatNumber(root.extras.alerts.total)))
      }
      if (root.extras.warning) parts.push(strings.t("insights.warning").arg(strings.t("error." + root.extras.warning)))
    }
    if (root.queryFooterText !== "") parts.push(root.queryFooterText)
    return parts.join(" · ")
  }

  readonly property var failedChecks: detail && detail.checkItems
    ? detail.checkItems.filter(function(item) { return item.state === "failed" })
    : []
  readonly property var pendingChecks: detail && detail.checkItems
    ? detail.checkItems.filter(function(item) { return item.state === "pending" })
    : []
  readonly property var reviewGroups: Model.detailReviewGroups(detail)
  readonly property var manageItems: {
    if (!detail || composeMode !== "manage") return []
    var out = []
    var kind = manageKind
    if (kind === "label") {
      var labels = detail.labels || []
      for (var i = 0; i < labels.length; i++) out.push({ label: labels[i], value: labels[i] })
    } else if (kind === "assignee") {
      var people = detail.assignees || []
      for (var j = 0; j < people.length; j++) out.push({ label: people[j], value: people[j] })
    } else if (kind === "reviewer") {
      var req = detail.reviewRequests || []
      var refs = detail.reviewRequestRefs || []
      for (var k = 0; k < req.length; k++) {
        var ref = refs[k] || (String(req[k]).indexOf("team:") === 0 ? "" : req[k])
        if (ref) out.push({ label: String(req[k]).replace(/^team:/, ""), value: ref })
      }
    }
    return out
  }
  readonly property var selectedInlineFile: {
    if (!detail || !detail.files || detail.files.length === 0) return null
    var index = Math.max(0, Math.min(inlineFileIndex, detail.files.length - 1))
    return detail.files[index]
  }
  readonly property var selectedThread: {
    if (!detail || !detail.threads || detail.threads.length === 0) return null
    var index = Math.max(0, Math.min(threadCursor, detail.threads.length - 1))
    return detail.threads[index]
  }
  readonly property string mergeReason: detail ? Model.mergeBlockReason(detail) : ""
  readonly property var mergeMethods: detail && detail.mergeMethods && detail.mergeMethods.length > 0
    ? detail.mergeMethods
    : ["merge"]
  readonly property bool isOwnPr: detail && data && data.viewer !== "" && detail.author === data.viewer
  readonly property bool canApprove: detail && data && data.viewer !== "" && detail.author !== data.viewer
  readonly property bool isGitLab: {
    if (detail && detail.platform) return detail.platform === "gitlab"
    if (data && data.platform) return data.platform === "gitlab"
    return platformSetting === "gitlab"
  }

  // ---- Open / close / IPC -------------------------------------------------

  function open() {
    openFromHotkey()
  }

  function openFromHotkey() {
    root.controller.show()
    if (!root.data && !root.loading) root.refresh(false)
    else if (Date.now() - root.lastAttemptMs > 15000) root.refresh(false)
  }

  function close() {
    root.cancelConfirm()
    root.threadDetailOpen = false
    root.threadDetail = null
    root.resourceOpen = false
    root.resourceKind = ""
    root.resourcePr = null
    root.actionDetail = null
    root.fileDiffOpen = false
    root.fileDiffPath = ""
    root.fileDiff = null
    root.fileComposeOpen = false
    root.fileComposeText = ""
    root.issueOpen = false
    root.issueKey = ""
    root.issueDetail = null
    root.issueComposeMode = ""
    root.issueComposeText = ""
    root.filterOpen = false
    root.settingsOpen = false
    root.insightsOpen = false
    root.resetSearchState()
    root.resetComposeState()
    root.toast = ""
    root.detailOpen = false
    root.detailKey = ""
    root.detailRequestKey = ""
    root.detail = null
    root.detailError = ""
    root.detailLoading = false
    root.controller.hide()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  // Called when the shell dismisses the panel from an outside click. A pinned
  // panel ignores that dismissal and closes only through Esc, its bar icon,
  // IPC, or an explicit action.
  function requestDismiss() {
    if (root.pinned) return
    root.close()
  }

  function togglePin() {
    root.persistSetting("pinPanel", !root.pinned)
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  onOpenedChanged: if (!root.opened) {
    root.cancelConfirm()
    root.threadDetailOpen = false
    root.threadDetail = null
    root.resourceOpen = false
    root.resourceKind = ""
    root.resourcePr = null
    root.actionDetail = null
    root.fileDiffOpen = false
    root.fileDiffPath = ""
    root.fileDiff = null
    root.fileComposeOpen = false
    root.fileComposeText = ""
    root.issueOpen = false
    root.issueKey = ""
    root.issueDetail = null
    root.issueComposeMode = ""
    root.issueComposeText = ""
    root.filterOpen = false
    root.settingsOpen = false
    root.insightsOpen = false
    root.resetSearchState()
    root.resetComposeState()
    root.toast = ""
    root.undoAvailable = false
    root.undoItems = []
    root.undoThreadId = ""
    root.pendingInboxThreadId = ""
    undoTimer.stop()
    if (root.detailOpen) root.closeDetail()
  }

  Component.onCompleted: root.syncFilterFromSettings()

  onSettingsChanged: root.syncFilterFromSettings()

  // ---- List fetch ---------------------------------------------------------

  function appendDemoArgs(cmd) {
    if (!root.demoMode) return cmd
    cmd.push("--demo")
    if (root.demoScenarioSetting !== "default") cmd.push("--demo-scenario", root.demoScenarioSetting)
    return cmd
  }

  function refresh(force) {
    if (root.loading) {
      if (force) root.refreshPending = true
      return
    }
    root.loading = true
    root.lastAttemptMs = Date.now()
    var forced = force === true
    var cmd = ["python3", root.helperPath]
    cmd = root.appendDemoArgs(cmd)
    cmd = cmd.concat([
      "list",
      "--limit", String(root.maxItems),
      "--cache-seconds", forced ? "0" : "10",
      "--authored-query", root.authoredQuerySetting,
      "--review-query", root.reviewQuerySetting,
      "--platform", root.platformSetting,
      "--host", root.hostSetting,
      "--account", root.accountSetting
    ])
    if (forced) cmd.push("--force")
    listProc.command = cmd
    listProc.running = true
    if (forced && root.detailOpen && !root.detailLoading) root.fetchDetail()
  }

  function fetchExtras(force) {
    if (extrasProc.running) return
    root.extrasLoading = true
    var cmd = ["python3", root.helperPath]
    cmd = root.appendDemoArgs(cmd)
    cmd = cmd.concat([
      "extras",
      "--cache-seconds", force === true ? "0" : "300",
      "--platform", root.platformSetting,
      "--host", root.hostSetting,
      "--account", root.accountSetting
    ])
    if (force === true) cmd.push("--force")
    extrasProc.command = cmd
    extrasProc.running = true
  }

  function handleExtras(raw) {
    root.extrasLoading = false
    var result = Model.parseExtras(raw, root.hostSetting, root.platformSetting)
    if (result.ok) {
      root.extras = result.data
      root.insightsSelectedDay = ""
      root.insightsRepoQuery = ""
    }
  }

  function handleList(raw) {
    root.loading = false
    var result = Model.parseList(raw)
    if (!result.ok) {
      root.errorCode = result.error
      root.errorDetail = result.message
      root.retryAt = result.retryAt || ""
      root.retrySeconds = result.retrySeconds || 0
      if (root.refreshPending) {
        root.refreshPending = false
        Qt.callLater(function() { root.refresh(true) })
      }
      return
    }
    root.data = result.data
    root.errorCode = result.data.warning
    root.errorDetail = ""
    root.retryAt = result.data.retryAt
    root.retrySeconds = result.data.retrySeconds
    var generated = Date.parse(String(result.data.generatedAt || ""))
    root.lastSuccessMs = isFinite(generated) ? generated : Date.now()
    root.ensureFilterValid()
    root.ensureSelection()
    if (root.detailOpen && !root.detailLoading && !root.actionRunning) root.fetchDetail()
    root.fetchExtras(false)
    root.handleEvents(result.data.events, result.data.eventsMore)
    if (root.refreshPending) {
      root.refreshPending = false
      Qt.callLater(function() { root.refresh(true) })
    }
  }

  function ensureSelection() {
    var rows = root.rowsData
    var ids = Model.navIds(rows)
    if (ids.length === 0) {
      root.selectedId = ""
      if (root.detailOpen) root.closeDetail()
      if (root.issueOpen) root.closeIssue()
      return
    }
    if (root.detailOpen) {
      if (ids.indexOf(root.detailKey) < 0) root.closeDetail()
      return
    }
    if (root.issueOpen) {
      if (ids.indexOf(root.selectedId) < 0) root.closeIssue()
      return
    }
    if (ids.indexOf(root.selectedId) < 0) root.selectedId = ids[0]
  }

  onRowsDataChanged: root.ensureSelection()

  // ---- Notifications ------------------------------------------------------

  function handleEvents(events, more) {
    if (!root.notifyEnabled) return
    var allowed = Model.allowedEvents(events, {
      notifyReviewRequests: root.notifyReviewRequests,
      notifyFailures: root.notifyFailures,
      notifyReady: root.notifyReady
    })
    var scoped = []
    for (var j = 0; j < allowed.length; j++) {
      if (root.filterKey !== "all" && Model.ownerOf(allowed[j]) !== root.filterKey) continue
      if (!Model.isPrVisible(allowed[j], {
        hidden: root.hiddenRules,
        focusMode: root.focusMode,
        focusOwners: root.focusRules
      })) continue
      scoped.push(allowed[j])
    }
    allowed = scoped
    var extra = (root.filterKey === "all" && !root.focusMode && root.hiddenRules.length === 0)
      ? (Number(more) || 0)
      : 0
    if (allowed.length === 0 && extra === 0) return
    if (allowed.length > 3 || extra > 0) {
      var total = allowed.length + extra
      root.sendNotification(strings.t("notify.summary.title"), strings.t("notify.summary.body").arg(Commons.I18n.formatNumber(total)))
      return
    }
    for (var i = 0; i < allowed.length; i++) root.sendEventNotification(allowed[i])
  }

  function sendEventNotification(ev) {
    var key = "notify." + ev.kind
    var title = strings.t(key + ".title")
    var body = ""
    if (ev.private) {
      body = strings.t("notify.private.body")
    } else {
      var safeTitle = ev.title !== ""
        && ev.title.indexOf("<") < 0
        && ev.title.indexOf(">") < 0
        && ev.title.indexOf("&") < 0
        && ev.title.indexOf("\\") < 0
        && ev.title.indexOf("://") < 0
      if (safeTitle) {
        body = strings.t(key + ".body").arg(ev.repo).arg(Commons.I18n.formatNumber(ev.number)).arg(ev.title)
      } else {
        body = strings.t("notify.plain.body").arg(ev.repo).arg(Commons.I18n.formatNumber(ev.number))
      }
    }
    root.sendNotification(title, body)
  }

  function sendNotification(title, body) {
    Util.execArgv(["notify-send", "-a", "PRaias", title, body])
  }

  // ---- Formatting helpers -------------------------------------------------

  function ageText(iso) {
    var parts = Model.ageParts(iso, Date.now())
    if (parts.unit === "now") return strings.t("pr.age.now")
    return strings.t("pr.age." + parts.unit).arg(Commons.I18n.formatNumber(parts.n))
  }

  function statusText(pr) {
    if (!pr) return ""
    if (pr.action === true) return strings.t("actions.state." + (pr.actionState || "none"))
    if (pr.alert === true) return strings.t("alerts.severity." + (pr.severity || "medium"))
    if (pr.recent === true) return strings.t(pr.merged ? "recent.merged" : "recent.closed")
    if (pr.inbox === true) return strings.t("inbox.type." + (pr.type || "other"))
    if (pr.status === "failing") {
      var count = pr.checks && pr.checks.failed > 0 ? " " + Commons.I18n.formatNumber(pr.checks.failed) : ""
      return strings.t("pr.status.failing") + count
    }
    if (pr.status === "running") {
      return strings.t("pr.status.running")
        .arg(Commons.I18n.formatNumber(pr.checks.passed))
        .arg(Commons.I18n.formatNumber(pr.checks.total))
    }
    if (pr.status === "passing") return strings.t("pr.status.passing")
    return strings.t("pr.status.none")
  }

  function statusColor(status) {
    if (status === "inbox" || status === "merged") return root.accentColor
    if (status === "closed") return Util.alpha(root.contentForeground, 0.45)
    if (status === "failing") return root.urgentColor
    if (status === "running") return root.contentForeground
    if (status === "passing") return root.accentColor
    return Util.alpha(root.contentForeground, 0.35)
  }

  function statusTextColor(status) {
    if (status === "inbox" || status === "merged") return root.accentColor
    if (status === "closed") return root.dimForeground
    if (status === "failing") return root.urgentColor
    if (status === "running") return root.contentForeground
    return root.dimForeground
  }

  function prMeta(pr, section) {
    if (!pr) return ""
    if (pr.action === true) {
      var actionParts = [pr.repo]
      if (pr.workflow !== "") actionParts.push(pr.workflow)
      if (pr.branch !== "") actionParts.push(pr.branch)
      actionParts.push(strings.t("pr.updated").arg(root.ageText(pr.updatedAt)))
      return actionParts.join(" · ")
    }
    if (pr.alert === true) {
      var alertParts = [pr.repo, strings.t("alerts.kind." + (pr.alertKind || "dependabot"))]
      alertParts.push(strings.t("pr.updated").arg(root.ageText(pr.updatedAt)))
      return alertParts.join(" · ")
    }
    if (pr.recent === true) {
      var recentParts = [pr.repo + "#" + Commons.I18n.formatNumber(pr.number)]
      recentParts.push(strings.t(pr.merged ? "recent.merged" : "recent.closed"))
      recentParts.push(strings.t("pr.updated").arg(root.ageText(pr.recentAt || pr.updatedAt)))
      return recentParts.join(" · ")
    }
    if (pr.inbox === true) {
      var inboxParts = [pr.repo + "#" + Commons.I18n.formatNumber(pr.number)]
      inboxParts.push(strings.t("inbox.kind." + pr.kind))
      if (pr.reason !== "" && pr.reason !== pr.kind) inboxParts.push(pr.reason)
      inboxParts.push(strings.t("pr.updated").arg(root.ageText(pr.updatedAt)))
      return inboxParts.join(" · ")
    }
    var parts = [pr.repo + "#" + Commons.I18n.formatNumber(pr.number)]
    if (pr.isDraft) parts.push(strings.t("pr.draft"))
    var rk = Model.reviewKey(pr.reviewDecision)
    if (rk !== "") parts.push(strings.t("pr.review." + rk))
    if (section === "review") {
      var info = Model.docketInfo(pr, "me", { now: Date.now(), dueHours: root.docketDueHours })
      parts.push(strings.t("docket.waiting_age").arg(root.ageText(pr.createdAt || pr.updatedAt)))
      if (info.overdue) parts.push(strings.t("docket.overdue"))
    } else if (section === "mine") {
      parts.push(strings.t("docket.waiting_others"))
    }
    parts.push(strings.t("pr.updated").arg(root.ageText(pr.updatedAt)))
    return parts.join(" · ")
  }

  function mergeStateText(status) {
    var known = ["BEHIND", "BLOCKED", "CLEAN", "DIRTY", "DRAFT", "HAS_HOOKS", "UNKNOWN", "UNSTABLE"]
    var value = String(status || "")
    var key = known.indexOf(value) >= 0 ? value : "UNKNOWN"
    return strings.t("merge_state." + key)
  }

  function mergeMethod() {
    var methods = root.mergeMethods
    var index = Math.max(0, Math.min(root.methodIndex, methods.length - 1))
    return methods[index]
  }

  function cycleMethod(delta) {
    var count = root.mergeMethods.length
    if (count <= 0) return
    root.methodIndex = (root.methodIndex + delta + count) % count
  }

  function checksSummaryLine(checks) {
    if (!checks) return ""
    var parts = []
    if (checks.failed > 0) parts.push(strings.t("checks.state.failed") + " " + Commons.I18n.formatNumber(checks.failed))
    if (checks.pending > 0) parts.push(strings.t("checks.state.pending") + " " + Commons.I18n.formatNumber(checks.pending))
    if (checks.passed > 0) parts.push(strings.t("checks.state.passed") + " " + Commons.I18n.formatNumber(checks.passed))
    return parts.join(" · ")
  }

  function truncatedText() {
    if (!root.data) return ""
    var parts = []
    if (root.data.totalAuthored > root.rawAuthored.length) {
      parts.push(strings.t("header.truncated")
        .arg(Commons.I18n.formatNumber(root.rawAuthored.length))
        .arg(Commons.I18n.formatNumber(root.data.totalAuthored)))
    }
    if (root.data.totalReviewRequests > root.rawReviews.length) {
      parts.push(strings.t("header.truncated")
        .arg(Commons.I18n.formatNumber(root.rawReviews.length))
        .arg(Commons.I18n.formatNumber(root.data.totalReviewRequests)))
    }
    return parts.join(" · ")
  }

  function updatedLine() {
    if (root.lastSuccessMs <= 0) return ""
    return strings.t("header.updated").arg(root.ageText(new Date(root.lastSuccessMs).toISOString()))
  }

  function retryText(seconds) {
    var total = Math.max(0, Math.floor(Number(seconds) || 0))
    if (total < 60) return strings.t("pr.age.s").arg(Commons.I18n.formatNumber(total))
    if (total < 3600) return strings.t("pr.age.m").arg(Commons.I18n.formatNumber(Math.ceil(total / 60)))
    return strings.t("pr.age.h").arg(Commons.I18n.formatNumber(Math.ceil(total / 3600)))
  }

  function errorLineText() {
    var parts = []
    if (root.data && root.data.partial) parts.push(strings.t("error.partial"))
    if (root.errorCode !== "") parts.push(strings.t("error." + root.errorCode))
    if (root.retrySeconds > 0) parts.push(strings.t("error.retry_in").arg(root.retryText(root.retrySeconds)))
    return parts.join(" · ")
  }

  function actionRunningText() {
    if (root.actionKind === "merge") return strings.t("action.merging")
    if (root.actionKind === "close") return strings.t("action.closing")
    if (root.actionKind === "approve") return strings.t("action.approving")
    if (root.actionKind === "edit-title" || root.actionKind === "edit-body"
        || root.actionKind === "add-label" || root.actionKind === "remove-label"
        || root.actionKind === "add-assignee" || root.actionKind === "remove-assignee"
        || root.actionKind === "add-reviewer" || root.actionKind === "remove-reviewer") {
      return strings.t("action.saving")
    }
    if (root.actionKind === "resolve-thread" || root.actionKind === "unresolve-thread"
        || root.actionKind === "reply-thread") {
      return strings.t("action.saving")
    }
    if (root.actionKind === "mark-read" || root.actionKind === "mark-all-read"
        || root.actionKind === "undo-read") {
      return strings.t("action.saving")
    }
    if (root.actionKind === "docket-drain" || root.actionKind === "docket-undrain") {
      return strings.t("action.saving")
    }
    if (root.actionKind === "local-open" || root.actionKind === "local-checkout"
        || root.actionKind === "issue-comment" || root.actionKind === "issue-add-label"
        || root.actionKind === "issue-add-assignee" || root.actionKind === "issue-remove-label"
        || root.actionKind === "issue-remove-assignee" || root.actionKind === "issue-close"
        || root.actionKind === "issue-reopen" || root.actionKind === "inline-comment"
        || root.actionKind === "dismiss-review" || root.actionKind === "action-rerun"
        || root.actionKind === "action-cancel" || root.actionKind === "unsubscribe-thread") {
      return strings.t("action.saving")
    }
    return ""
  }

  function startActionConfirm(mode) {
    var target = root.selectedPr
    if (!target || target.action !== true || root.actionRunning) return
    if (mode === "action-cancel" && target.actionState !== "running") return
    root.cancelConfirm()
    root.pendingActionRepo = target.repo
    root.pendingActionRunId = target.runId
    root.pendingActionFailed = false
    root.confirmValue = target.repo + "#" + String(target.runId)
    root.confirmMode = mode
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function confirmText() {
    if (root.confirmMode === "issue-close" || root.confirmMode === "issue-reopen") {
      return strings.t(root.confirmMode === "issue-close" ? "confirm.issue_close" : "confirm.issue_reopen")
        .arg(root.issueDetail ? root.issueDetail.repo : "")
        .arg(root.issueDetail ? Commons.I18n.formatNumber(root.issueDetail.number) : "")
    }
    if (root.confirmMode === "issue-remove-label" || root.confirmMode === "issue-remove-assignee") {
      return strings.t(root.confirmMode === "issue-remove-label" ? "confirm.issue_remove_label" : "confirm.issue_remove_assignee")
        .arg(root.confirmValue)
        .arg(root.issueDetail ? root.issueDetail.repo : "")
        .arg(root.issueDetail ? Commons.I18n.formatNumber(root.issueDetail.number) : "")
    }
    if (root.confirmMode === "alert-dismiss" || root.confirmMode === "alert-reopen") {
      return strings.t(root.confirmMode === "alert-dismiss" ? "confirm.alert_dismiss" : "confirm.alert_reopen")
        .arg(root.resourcePr ? root.resourcePr.repo : "")
        .arg(root.resourcePr ? Commons.I18n.formatNumber(root.resourcePr.number) : "")
    }
    if (root.confirmMode === "action-rerun") {
      if (root.pendingActionFailed) {
        return strings.t("confirm.action_rerun_failed").arg(root.pendingActionRepo).arg(Commons.I18n.formatNumber(root.pendingActionRunId))
      }
      return strings.t("confirm.action_rerun").arg(root.pendingActionRepo).arg(Commons.I18n.formatNumber(root.pendingActionRunId))
    }
    if (root.confirmMode === "action-cancel") {
      return strings.t("confirm.action_cancel").arg(root.pendingActionRepo).arg(Commons.I18n.formatNumber(root.pendingActionRunId))
    }
    if (root.confirmMode === "unsubscribe-thread") {
      var muted = root.notificationByThreadId(root.confirmValue)
      var mutedLabel = muted ? muted.repo + "#" + Commons.I18n.formatNumber(muted.number) : ""
      return strings.t("confirm.unsubscribe").arg(mutedLabel)
    }
    if (root.confirmMode === "unsubscribe-all") {
      return strings.t("confirm.unsubscribe_all").arg(Commons.I18n.formatNumber(root.inboxThreadItems().length))
    }
    if (root.confirmMode === "mark-read") {
      var notif = root.notificationByThreadId(root.confirmValue)
      var notifLabel = notif ? notif.repo + "#" + Commons.I18n.formatNumber(notif.number) : ""
      return strings.t("confirm.mark_read").arg(notifLabel)
    }
    if (root.confirmMode === "mark-all-read") {
      var unread = root.inboxThreadItems().length
      return strings.t("confirm.mark_all_read").arg(Commons.I18n.formatNumber(unread))
    }
    if (!root.detail) return ""
    var d = root.detail
    if (root.confirmMode === "merge") {
      return strings.t("confirm.merge")
        .arg(d.repo)
        .arg(Commons.I18n.formatNumber(d.number))
        .arg(strings.t("merge." + root.mergeMethod()))
    }
    if (root.confirmMode === "close") {
      return strings.t("confirm.close").arg(d.repo).arg(Commons.I18n.formatNumber(d.number))
    }
    if (root.confirmMode === "approve") {
      return strings.t("confirm.approve").arg(d.repo).arg(Commons.I18n.formatNumber(d.number))
    }
    if (root.confirmMode === "unapprove") {
      return strings.t("confirm.unapprove").arg(d.repo).arg(Commons.I18n.formatNumber(d.number))
    }
    if (root.confirmMode === "local-open") {
      return strings.t("confirm.local_open").arg(root.confirmValue)
    }
    if (root.confirmMode === "local-checkout") {
      return strings.t("confirm.local_checkout")
        .arg(String(d.headRef || ""))
        .arg(root.confirmValue)
    }
    if (root.confirmMode === "local-worktree") {
      return strings.t("confirm.local_worktree")
        .arg(String(d.headRef || ""))
        .arg(root.confirmValue)
    }
    if (root.confirmMode.indexOf("remove-") === 0) {
      var removeKind = root.confirmMode.slice(7)
      return strings.t("confirm.remove_" + removeKind)
        .arg(root.confirmValue)
        .arg(d.repo)
        .arg(Commons.I18n.formatNumber(d.number))
    }
    if (root.confirmMode === "resolve-thread" || root.confirmMode === "unresolve-thread") {
      var targetLabel = root.threadLabel(root.confirmValue)
      if (targetLabel === "") targetLabel = d.repo + "#" + Commons.I18n.formatNumber(d.number)
      return strings.t("confirm." + root.confirmMode.replace("-", "_")).arg(targetLabel)
    }
    return ""
  }

  function mirrorArrows(text) {
    var value = String(text || "")
    if (!Commons.I18n.rightToLeft) return value
    return value.replace(/←/g, "\u0001").replace(/→/g, "←").replace(/\u0001/g, "→")
  }

  function confirmHint() {
    if (root.confirmMode === "") return ""
    var key = root.confirmMode
    if (key === "action-rerun" || key === "action-cancel" || key === "unsubscribe-thread"
        || key === "unsubscribe-all" || key.indexOf("alert-") === 0 || key.indexOf("issue-") === 0) key = "mark-read"
    return root.mirrorArrows(strings.t("confirm.hint." + key))
  }

  // ---- Navigation and actions --------------------------------------------

  function revealRow(id) {
    var content = panel.loadedContent
    if (content && content.revealRow) content.revealRow(id)
  }

  function scrollToTop() {
    var content = panel.loadedContent
    if (content && content.scrollToTop) content.scrollToTop()
  }

  function scrollToBottom() {
    var content = panel.loadedContent
    if (content && content.scrollToBottom) content.scrollToBottom()
  }

  function moveSelection(dy) {
    if (root.detailOpen || root.issueOpen || dy === 0) return
    var next = Model.nextId(root.rowsData, root.selectedId, dy)
    if (next !== "" && next !== root.selectedId) {
      root.selectedId = next
      Qt.callLater(function() { root.revealRow(next) })
    }
  }

  function toggleSort() {
    var order = ["status", "date", "updated", "age", "clock"]
    var index = order.indexOf(root.sortMode)
    root.sortMode = order[(index + 1) % order.length]
    root.persistSetting("sortBy", root.sortMode)
  }

  function toggleGroup() {
    var order = ["owner", "repo", "none"]
    var index = order.indexOf(root.groupBy)
    root.groupBy = order[(index + 1) % order.length]
    root.persistSetting("groupBy", root.groupBy)
  }

  function cycleInboxReason() {
    var order = ["", "mention", "assign", "review_requested", "ci_activity", "author", "comment", "team_mention"]
    var index = order.indexOf(root.inboxReasonFilter)
    root.inboxReasonFilter = order[(index + 1) % order.length]
  }

  function cycleInboxType() {
    var order = ["", "pr", "issue"]
    var index = order.indexOf(root.inboxTypeFilter)
    root.inboxTypeFilter = order[(index + 1) % order.length]
  }

  function toggleFocusMode() {
    root.persistSetting("focusMode", !root.focusMode)
  }

  function focusOwnerSelected(owner) {
    var rules = root.focusRules
    var wanted = String(owner || "").toLowerCase()
    if (wanted === "") return false
    for (var i = 0; i < rules.length; i++) {
      var rule = String(rules[i] || "")
      if (rule.charAt(0) === "!") continue
      var value = rule.toLowerCase()
      if (value === wanted || value.indexOf(wanted + "/") === 0) return true
    }
    return false
  }

  function toggleFocusOwner(owner) {
    var wantedKey = String(owner || "")
    if (wantedKey === "") return
    var wanted = wantedKey.toLowerCase()
    var rules = root.focusRules.slice()
    var kept = []
    var had = false
    for (var i = 0; i < rules.length; i++) {
      var rule = String(rules[i] || "")
      var raw = rule.charAt(0) === "!" ? rule.slice(1) : rule
      var value = raw.toLowerCase()
      if (value === wanted || value.indexOf(wanted + "/") === 0) {
        had = true
        continue
      }
      kept.push(rule)
    }
    if (!had) kept.push(wantedKey)
    root.persistSetting("focusOwners", kept)
  }

  function openSearch() {
    if (root.detailOpen) root.closeDetail()
    if (root.issueOpen) root.closeIssue()
    root.filterOpen = false
    root.settingsOpen = false
    root.searchEditing = true
    root.focusSearchField()
  }

  function focusSearchField() {
    Qt.callLater(function() {
      var content = panel.loadedContent
      if (content && content.focusSearchField) content.focusSearchField()
    })
  }

  function finishSearchEdit() {
    root.searchEditing = false
    var content = panel.loadedContent
    if (content) content.forceActiveFocus()
    root.ensureSelection()
    Qt.callLater(function() { root.revealRow(root.selectedId) })
  }

  function clearSearch() {
    root.searchQuery = ""
    root.searchEditing = false
    var content = panel.loadedContent
    if (content && content.resetSearchField) content.resetSearchField()
    if (content) content.forceActiveFocus()
    root.ensureSelection()
  }

  function resetSearchState() {
    root.searchQuery = ""
    root.searchEditing = false
    var content = panel.loadedContent
    if (content && content.resetSearchField) content.resetSearchField()
  }

  function composeTitle() {
    if (!root.detail) return ""
    var args = [root.detail.repo, String(root.detail.number)]
    if (root.composeMode === "comment") return strings.t("compose.comment").arg(args[0]).arg(args[1])
    if (root.composeMode === "request-changes") return strings.t("compose.changes").arg(args[0]).arg(args[1])
    if (root.composeMode === "edit-title") return strings.t("compose.edit_title").arg(args[0]).arg(args[1])
    if (root.composeMode === "edit-body") return strings.t("compose.edit_body").arg(args[0]).arg(args[1])
    if (root.composeMode === "reply-thread") {
      var target = root.replyThreadPath + (root.replyThreadLine > 0 ? ":" + String(root.replyThreadLine) : "")
      return strings.t("compose.reply_thread").arg(target)
    }
    if (root.composeMode === "manage") {
      return strings.t("compose.manage_" + root.manageKind).arg(args[0]).arg(args[1])
    }
    if (root.composeMode === "inline-comment") {
      var inlineFile = root.selectedInlineFile
      return strings.t("compose.inline_comment")
        .arg(inlineFile ? inlineFile.path : "")
        .arg(Commons.I18n.formatNumber(root.composeInlineLine))
    }
    if (root.composeMode === "dismiss-review") {
      return strings.t("compose.dismiss_review").arg(args[0]).arg(args[1])
    }
    if (root.composeMode === "approve-comment") {
      return strings.t("compose.approve_comment").arg(args[0]).arg(args[1])
    }
    return ""
  }

  function composePlaceholder() {
    if (root.composeMode === "edit-title") return strings.t("compose.title_placeholder")
    if (root.composeMode === "edit-body") return strings.t("compose.body_placeholder")
    if (root.composeMode === "reply-thread") return strings.t("compose.reply_placeholder")
    if (root.composeMode === "manage") return strings.t("compose.add_" + root.manageKind + "_placeholder")
    if (root.composeMode === "inline-comment") return strings.t("compose.inline_placeholder")
    if (root.composeMode === "dismiss-review") return strings.t("compose.dismiss_placeholder")
    if (root.composeMode === "approve-comment") return strings.t("compose.approve_placeholder")
    return strings.t(root.composeMode === "comment" ? "compose.comment_placeholder" : "compose.changes_placeholder")
  }

  function composeMaxLength() {
    if (root.composeMode === "edit-title") return 256
    if (root.composeMode === "manage") return root.manageKind === "label" ? 50 : 120
    return 2000
  }

  function composeMultiline() {
    return root.composeMode === "edit-body" || root.composeMode === "reply-thread"
      || root.composeMode === "inline-comment"
  }

  function openThreadDetail(thread) {
    if (!root.detail || !thread || !thread.id) return
    for (var i = 0; i < root.detail.threads.length; i++) {
      if (root.detail.threads[i].id === thread.id) {
        root.threadCursor = i
        break
      }
    }
    root.threadDetailOpen = true
    root.threadDetail = null
    root.threadDetailError = ""
    root.fetchThreadDetail(thread.id)
  }

  function closeThreadDetail() {
    root.threadDetailOpen = false
    root.threadDetail = null
    root.threadDetailError = ""
    root.threadDetailLoading = false
  }

  function fetchThreadDetail(threadId) {
    if (!root.detail || !threadId || threadDetailProc.running) return
    root.threadDetailLoading = true
    root.threadDetailError = ""
    var cmd = ["python3", root.helperPath]
    cmd = root.appendDemoArgs(cmd)
    cmd = cmd.concat([
      "thread-detail", "--repo", root.detail.repo,
      "--number", String(root.detail.number),
      "--thread-id", threadId,
      "--platform", root.platformSetting,
      "--host", root.hostSetting, "--account", root.accountSetting
    ])
    threadDetailProc.command = cmd
    threadDetailProc.running = true
  }

  function handleThreadDetail(raw) {
    root.threadDetailLoading = false
    var result = Model.parseThreadDetail(raw)
    if (result.ok) {
      root.threadDetail = result.thread
      root.threadDetailError = ""
    } else {
      root.threadDetailError = result.error
    }
  }

  function threadDetailSource() {
    return root.threadDetail !== null ? root.threadDetail : root.selectedThread
  }

  function threadDetailTitle() {
    var thread = root.threadDetailSource()
    if (!thread) return ""
    return (thread.path || "") + (thread.line > 0 ? ":" + String(thread.line) : "")
  }

  function threadDetailIsResolved() {
    var thread = root.threadDetailSource()
    return thread ? thread.isResolved === true : false
  }

  function threadDetailComments() {
    if (root.threadDetail && root.threadDetail.comments) return root.threadDetail.comments
    var thread = root.selectedThread
    return thread && thread.comments ? thread.comments : []
  }

  function threadDetailHunk() {
    return root.threadDetail && root.threadDetail.hunk ? root.threadDetail.hunk : []
  }

  function threadDetailCommentsTotal() {
    var thread = root.threadDetailSource()
    if (!thread) return 0
    return Math.max(Number(thread.commentsTotal || 0), root.threadDetailComments().length)
  }

  function threadDetailIsTargetLine(line) {
    var thread = root.threadDetailSource()
    if (!thread || !line) return false
    var target = Number(thread.line || 0)
    return target > 0 && (Number(line.newLine || 0) === target || Number(line.oldLine || 0) === target)
  }

  function threadDetailResolve() {
    root.closeThreadDetail()
    root.startThreadResolve()
  }

  function threadDetailReply() {
    root.closeThreadDetail()
    root.startCompose("reply-thread")
  }

  function threadDetailOpenPr() {
    root.closeThreadDetail()
    root.actionOpen()
  }

  function threadDetailCopyLink() {
    root.actionCopy()
  }

  function openResource(pr, kind) {
    if (!pr) return
    root.cancelConfirm()
    root.resourceOpen = true
    root.resourceKind = kind
    root.resourcePr = pr
    root.actionDetail = null
    root.actionDetailError = ""
    root.pendingActionFailed = false
    if (kind === "action") root.fetchActionDetail()
  }

  function closeResource() {
    root.resourceOpen = false
    root.resourceKind = ""
    root.resourcePr = null
    root.actionDetail = null
    root.actionDetailError = ""
    root.actionDetailLoading = false
    root.pendingActionFailed = false
  }

  function fetchActionDetail() {
    if (!root.resourcePr || root.resourcePr.action !== true || actionDetailProc.running) return
    root.actionDetailLoading = true
    root.actionDetailError = ""
    var cmd = ["python3", root.helperPath]
    cmd = root.appendDemoArgs(cmd)
    cmd = cmd.concat([
      "action-detail", "--repo", root.resourcePr.repo,
      "--run-id", String(root.resourcePr.runId),
      "--platform", root.platformSetting,
      "--host", root.hostSetting, "--account", root.accountSetting
    ])
    actionDetailProc.command = cmd
    actionDetailProc.running = true
  }

  function handleActionDetail(raw) {
    root.actionDetailLoading = false
    var result = Model.parseActionDetail(raw)
    if (result.ok) {
      root.actionDetail = result.detail
      root.actionDetailError = ""
    } else {
      root.actionDetailError = result.error
    }
  }

  function openUrl(url) {
    if (!url) return
    root.runAction("open", ["open", "--url", url, "--mode", root.openMode])
  }

  function startResourceRerunFailed() {
    if (!root.resourcePr || root.resourcePr.action !== true || root.actionRunning) return
    root.pendingActionRepo = root.resourcePr.repo
    root.pendingActionRunId = root.resourcePr.runId
    root.pendingActionFailed = true
    root.confirmValue = root.resourcePr.repo + "#" + String(root.resourcePr.runId)
    root.confirmMode = "action-rerun"
  }

  function startAlertConfirm(state) {
    if (!root.resourcePr || root.resourcePr.alert !== true || root.actionRunning) return
    if (state !== "dismissed" && state !== "open") return
    root.pendingActionRepo = root.resourcePr.repo
    root.pendingActionRunId = root.resourcePr.number
    root.pendingActionFailed = false
    root.confirmMode = state === "dismissed" ? "alert-dismiss" : "alert-reopen"
  }

  function openFileDiff(index) {
    if (!root.detail || !root.detail.files || root.detail.files.length === 0) return
    var safeIndex = Math.max(0, Math.min(index, root.detail.files.length - 1))
    root.inlineFileIndex = safeIndex
    var file = root.detail.files[safeIndex]
    if (!file) return
    root.fileDiffOpen = true
    root.fileDiffPath = file.path
    root.fileDiff = null
    root.fileDiffError = ""
    root.fileDiffCursor = 0
    root.fileDiffAnchor = 0
    root.fileComposeOpen = false
    root.fileComposeText = ""
    root.fetchFileDiff()
  }

  function closeFileDiff() {
    root.fileDiffOpen = false
    root.fileDiffPath = ""
    root.fileDiff = null
    root.fileDiffError = ""
    root.fileDiffLoading = false
    root.fileComposeOpen = false
    root.fileComposeText = ""
  }

  function fetchFileDiff() {
    if (!root.detail || root.fileDiffPath === "" || fileDiffProc.running) return
    root.fileDiffLoading = true
    root.fileDiffError = ""
    var cmd = ["python3", root.helperPath]
    cmd = root.appendDemoArgs(cmd)
    cmd = cmd.concat([
      "file-diff", "--repo", root.detail.repo, "--number", String(root.detail.number),
      "--path", root.fileDiffPath,
      "--platform", root.platformSetting,
      "--host", root.hostSetting, "--account", root.accountSetting
    ])
    fileDiffProc.command = cmd
    fileDiffProc.running = true
  }

  function handleFileDiff(raw) {
    root.fileDiffLoading = false
    var result = Model.parseFileDiff(raw)
    if (result.ok) {
      root.fileDiff = result.file
      root.fileDiffError = ""
      root.fileDiffCursor = 0
      for (var i = 0; i < result.file.lines.length; i++) {
        if (root.fileDiffLineCommentable(i)) {
          root.fileDiffCursor = i
          root.fileDiffAnchor = i
          break
        }
      }
    } else {
      root.fileDiffError = result.error
    }
  }

  function fileDiffLineCommentable(index) {
    if (!root.fileDiff || !root.fileDiff.lines) return false
    if (index < 0 || index >= root.fileDiff.lines.length) return false
    var line = root.fileDiff.lines[index]
    if (["add", "del", "ctx"].indexOf(line.kind) < 0) return false
    return line.newLine > 0 || line.oldLine > 0
  }

  function moveFileDiffCursor(delta, extend) {
    if (!root.fileDiff || !root.fileDiff.lines || root.fileDiff.lines.length === 0) return
    var next = root.fileDiffCursor + delta
    while (next >= 0 && next < root.fileDiff.lines.length && !root.fileDiffLineCommentable(next)) next += delta
    if (next < 0 || next >= root.fileDiff.lines.length) return
    root.fileDiffCursor = next
    if (extend !== true) root.fileDiffAnchor = next
  }

  function selectFileDiffLine(index, extend) {
    if (!root.fileDiff || !root.fileDiff.lines) return
    if (index < 0 || index >= root.fileDiff.lines.length) return
    if (!root.fileDiffLineCommentable(index)) return
    root.fileDiffCursor = index
    if (extend !== true) root.fileDiffAnchor = index
  }

  function fileDiffSelected(index) {
    var low = Math.min(root.fileDiffAnchor, root.fileDiffCursor)
    var high = Math.max(root.fileDiffAnchor, root.fileDiffCursor)
    return index >= low && index <= high
  }

  function selectedFileDiffLine() {
    if (!root.fileDiff || !root.fileDiff.lines) return null
    if (!root.fileDiffLineCommentable(root.fileDiffCursor)) return null
    return root.fileDiff.lines[root.fileDiffCursor]
  }

  function selectedFileDiffRange() {
    if (!root.fileDiff || !root.fileDiff.lines) return null
    var low = Math.min(root.fileDiffAnchor, root.fileDiffCursor)
    var high = Math.max(root.fileDiffAnchor, root.fileDiffCursor)
    var first = -1
    var last = -1
    for (var i = low; i <= high; i++) {
      if (root.fileDiffLineCommentable(i)) {
        if (first < 0) first = i
        last = i
      }
    }
    if (first < 0 || last < 0) return null
    var lastLine = root.fileDiff.lines[last]
    var side = lastLine.newLine > 0 ? "RIGHT" : "LEFT"
    var startLine = 0
    var endLine = 0
    var count = 0
    for (var j = first; j <= last; j++) {
      var candidate = root.fileDiff.lines[j]
      if (side === "RIGHT" ? candidate.newLine > 0 : candidate.oldLine > 0) {
        if (count === 0) startLine = side === "RIGHT" ? candidate.newLine : candidate.oldLine
        endLine = side === "RIGHT" ? candidate.newLine : candidate.oldLine
        count += 1
      }
    }
    if (startLine <= 0 || endLine <= 0) return null
    if (startLine > endLine) {
      var swap = startLine
      startLine = endLine
      endLine = swap
    }
    return {
      startLine: startLine,
      endLine: endLine,
      side: side,
      multi: count > 1
    }
  }

  function fileComposeTitle() {
    if (!root.fileDiff) return ""
    var range = root.selectedFileDiffRange()
    if (!range) return ""
    if (range.multi && range.startLine !== range.endLine) {
      return strings.t("file.compose_range")
        .arg(root.fileDiffPath)
        .arg(Commons.I18n.formatNumber(range.startLine))
        .arg(Commons.I18n.formatNumber(range.endLine))
    }
    return strings.t("file.compose_title")
      .arg(root.fileDiffPath)
      .arg(Commons.I18n.formatNumber(range.endLine))
  }

  function startFileCompose() {
    if (!root.selectedFileDiffRange() || root.actionRunning) {
      if (!root.selectedFileDiffRange()) root.showToast(strings.t("file.invalid_range"), true)
      return
    }
    root.fileComposeOpen = true
    root.fileComposeText = ""
    var content = panel.loadedContent
    if (content && content.focusFileComposeField) Qt.callLater(function() { content.focusFileComposeField() })
  }

  function submitFileCompose() {
    var range = root.selectedFileDiffRange()
    if (!root.detail || !root.fileDiff || !range || root.actionRunning) {
      if (!range) root.showToast(strings.t("file.invalid_range"), true)
      return
    }
    if (root.fileComposeText.trim() === "") {
      root.showToast(strings.t("compose.empty"), true)
      return
    }
    root.fileComposeOpen = false
    var args = [
      "inline-comment", "--repo", root.detail.repo, "--number", String(root.detail.number),
      "--path", root.fileDiffPath, "--line", String(range.endLine), "--side", range.side,
      "--commit", root.detail.headSha, "--body", root.fileComposeText
    ]
    if (range.multi && range.startLine < range.endLine) {
      args.push("--start-line", String(range.startLine), "--start-side", range.side)
    }
    root.runAction("inline-comment", args)
    root.fileComposeText = ""
  }

  function startCompose(mode) {
    if (!root.detail || root.actionRunning) return
    if (mode !== "comment" && mode !== "request-changes" && mode !== "edit-title"
        && mode !== "edit-body" && mode !== "reply-thread" && mode !== "manage"
        && mode !== "inline-comment" && mode !== "dismiss-review" && mode !== "approve-comment") return
    if ((mode === "comment" || mode === "request-changes" || mode === "approve-comment") && !root.canApprove) return
    if (mode === "inline-comment" && !root.selectedInlineFile) return
    if (mode === "dismiss-review") {
      var review = root.dismissibleReview()
      if (!review) return
      root.composeTargetReviewId = review.id
    } else {
      root.composeTargetReviewId = ""
    }
    if (mode === "reply-thread") {
      var thread = root.selectedThread
      if (!thread) return
      root.replyThreadId = thread.id
      root.replyThreadPath = thread.path
      root.replyThreadLine = thread.line
    } else {
      root.replyThreadId = ""
      root.replyThreadPath = ""
      root.replyThreadLine = 0
    }
    root.cancelConfirm()
    root.composeMode = mode
    if (mode === "manage") root.manageKind = "label"
    if (mode === "inline-comment") root.composeInlineLine = 1
    root.composeText = mode === "edit-title"
      ? root.detail.title
      : (mode === "edit-body" ? root.detail.body : "")
    root.composeEditing = true
    root.toast = ""
    root.focusComposeField()
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function moveThreadCursor(delta) {
    if (!root.detail || !root.detail.threads || root.detail.threads.length === 0) return
    var count = root.detail.threads.length
    root.threadCursor = Math.max(0, Math.min(count - 1, root.threadCursor + delta))
  }

  function startThreadResolve() {
    var thread = root.selectedThread
    if (!thread || root.actionRunning) return
    root.cancelConfirm()
    root.confirmValue = thread.id
    root.confirmMode = thread.isResolved ? "unresolve-thread" : "resolve-thread"
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function threadLabel(threadId) {
    if (!root.detail || !root.detail.threads) return ""
    for (var i = 0; i < root.detail.threads.length; i++) {
      var thread = root.detail.threads[i]
      if (thread.id === threadId) {
        return thread.path + (thread.line > 0 ? ":" + String(thread.line) : "")
      }
    }
    return ""
  }

  function setManageKind(kind) {
    if (kind !== "label" && kind !== "assignee" && kind !== "reviewer") return
    root.manageKind = kind
    root.composeText = ""
    var content = panel.loadedContent
    if (content && content.resetComposeField) content.resetComposeField()
    root.focusComposeField()
  }

  function startRemoveMeta(value) {
    if (!root.detail || root.actionRunning) return
    if (value === undefined || value === null || String(value) === "") return
    var kind = root.manageKind
    root.finishCompose()
    root.cancelConfirm()
    root.confirmValue = String(value)
    root.confirmMode = "remove-" + kind
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function focusComposeField() {
    Qt.callLater(function() {
      var content = panel.loadedContent
      if (content && content.focusComposeField) content.focusComposeField()
    })
  }

  function dismissibleReview() {
    if (!root.detail || !root.detail.reviewDetails) return null
    for (var i = 0; i < root.detail.reviewDetails.length; i++) {
      var review = root.detail.reviewDetails[i]
      if (review.id && review.state !== "DISMISSED" && review.state !== "PENDING") return review
    }
    return null
  }

  function resetComposeState() {
    root.composeMode = ""
    root.composeText = ""
    root.manageKind = "label"
    root.composeTargetReviewId = ""
    root.composeInlineLine = 1
    root.replyThreadId = ""
    root.replyThreadPath = ""
    root.replyThreadLine = 0
    root.composeEditing = false
    var content = panel.loadedContent
    if (content && content.resetComposeField) content.resetComposeField()
  }

  function finishCompose() {
    root.resetComposeState()
    var content = panel.loadedContent
    if (content) content.forceActiveFocus()
  }

  function cancelCompose() {
    root.finishCompose()
  }

  function submitCompose() {
    if (!root.detail || root.actionRunning || root.composeMode === "") return
    var mode = root.composeMode
    var body = root.composeText.trim()
    var args = []
    if (mode === "comment" || mode === "request-changes") {
      if (mode === "comment" && body === "") {
        root.showToast(strings.t("compose.empty"), true)
        return
      }
      args = [mode, "--repo", root.detail.repo, "--number", String(root.detail.number), "--body", body]
    } else if (mode === "edit-title") {
      if (body === "") {
        root.showToast(strings.t("compose.empty_title"), true)
        return
      }
      if (body.length > 256) {
        root.showToast(strings.t("compose.title_long"), true)
        return
      }
      args = ["edit", "--repo", root.detail.repo, "--number", String(root.detail.number), "--title", body]
    } else if (mode === "edit-body") {
      if (root.composeText.length > 2000) {
        root.showToast(strings.t("compose.body_long"), true)
        return
      }
      args = ["edit", "--repo", root.detail.repo, "--number", String(root.detail.number), "--body", root.composeText]
    } else if (mode === "reply-thread") {
      if (root.composeText.trim() === "") {
        root.showToast(strings.t("compose.empty_reply"), true)
        return
      }
      if (root.composeText.length > 2000) {
        root.showToast(strings.t("compose.body_long"), true)
        return
      }
      if (root.replyThreadId === "") return
      args = [
        "reply-thread", "--thread-id", root.replyThreadId, "--body", root.composeText,
        "--repo", root.detail.repo, "--number", String(root.detail.number)
      ]
      root.runAction("reply-thread", args)
      root.finishCompose()
      return
    } else if (mode === "inline-comment") {
      if (!root.selectedInlineFile) return
      if (root.composeText.trim() === "") {
        root.showToast(strings.t("compose.empty"), true)
        return
      }
      if (root.composeText.length > 2000) {
        root.showToast(strings.t("compose.body_long"), true)
        return
      }
      args = [
        "inline-comment", "--repo", root.detail.repo, "--number", String(root.detail.number),
        "--path", root.selectedInlineFile.path,
        "--line", String(root.composeInlineLine),
        "--commit", root.detail.headSha,
        "--body", root.composeText
      ]
      root.runAction("inline-comment", args)
      root.finishCompose()
      return
    } else if (mode === "dismiss-review") {
      if (root.composeTargetReviewId === "") return
      args = [
        "dismiss-review", "--review-id", root.composeTargetReviewId,
        "--repo", root.detail.repo, "--number", String(root.detail.number),
        "--message", root.composeText, "--confirm"
      ]
      root.runAction("dismiss-review", args)
      root.finishCompose()
      return
    } else if (mode === "approve-comment") {
      if (root.composeText.length > 2000) {
        root.showToast(strings.t("compose.body_long"), true)
        return
      }
      args = [
        "approve", "--repo", root.detail.repo, "--number", String(root.detail.number),
        "--body", root.composeText
      ]
      root.runAction("approve", args)
      root.finishCompose()
      return
    } else if (mode === "manage") {
      var kind = root.manageKind
      if (body === "") {
        root.showToast(strings.t("compose.empty_value"), true)
        return
      }
      if (kind === "label") {
        if (body.length > 50) {
          root.showToast(strings.t("compose.label_long"), true)
          return
        }
        if (body.charAt(0) === "-" || /[\u0000-\u001f\u007f]/.test(body)) {
          root.showToast(strings.t("compose.invalid_label"), true)
          return
        }
      } else {
        if (body.length > 120
            || !/^(?:[A-Za-z0-9-]{1,39}(?:\/[A-Za-z0-9_.-]{1,100})?|@me|@copilot)$/.test(body)) {
          root.showToast(strings.t("compose.invalid_login"), true)
          return
        }
      }
      args = ["edit", "--repo", root.detail.repo, "--number", String(root.detail.number), "--add-" + kind, body]
      root.runAction("add-" + kind, args)
      root.finishCompose()
      return
    } else {
      return
    }
    root.runAction(mode, args)
    root.finishCompose()
  }

  function filterOptionIndex(key) {
    var options = root.filterOptions
    for (var i = 0; i < options.length; i++) {
      if (options[i].key === key) return i
    }
    return 0
  }

  function toggleFilter() {
    if (root.filterOpen) {
      root.filterOpen = false
      return
    }
    root.settingsOpen = false
    root.insightsOpen = false
    if (root.searchEditing) root.finishSearchEdit()
    root.filterCursor = root.filterOptionIndex(root.filterKey)
    root.filterOpen = true
  }

  function moveFilter(dy) {
    if (!root.filterOpen || dy === 0) return
    var options = root.filterOptions
    if (options.length === 0) return
    root.filterCursor = Math.max(0, Math.min(options.length - 1, root.filterCursor + dy))
  }

  function applyFilter(index) {
    var options = root.filterOptions
    if (index < 0 || index >= options.length) return
    root.filterKey = options[index].key
    root.filterOpen = false
    root.filterCursor = index
    root.toast = ""
    root.persistFilter()
  }

  function settingsItems() {
    var items = [
      "refresh",
      "badge",
      "notify",
      "notifyReviewRequests",
      "notifyFailures",
      "notifyReady",
      "filter",
      "pin"
    ]
    if (root.demoMode) items.splice(2, 0, "demoScenario")
    return items
  }

  function toggleSettings() {
    if (root.settingsOpen) {
      root.settingsOpen = false
      return
    }
    root.filterOpen = false
    root.insightsOpen = false
    if (root.searchEditing) root.finishSearchEdit()
    if (root.settingsCursor < 0 || root.settingsCursor >= root.settingsItems().length) root.settingsCursor = 0
    root.settingsOpen = true
  }

  function moveSettings(dy) {
    if (!root.settingsOpen || dy === 0) return
    var items = root.settingsItems()
    if (items.length === 0) return
    root.settingsCursor = Math.max(0, Math.min(items.length - 1, root.settingsCursor + dy))
  }

  function refreshIntervalLabel() {
    var sec = root.refreshSeconds
    if (sec < 60) return strings.t("pr.age.s").arg(Commons.I18n.formatNumber(sec))
    if (sec % 3600 === 0) return strings.t("pr.age.h").arg(Commons.I18n.formatNumber(sec / 3600))
    return strings.t("pr.age.m").arg(Commons.I18n.formatNumber(Math.round(sec / 60)))
  }

  function settingsKeyName(key) {
    if (key === "notifyReviewRequests") return "notify_review"
    if (key === "notifyFailures") return "notify_failures"
    if (key === "notifyReady") return "notify_ready"
    return key
  }

  function settingsValue(key) {
    if (key === "refresh") return root.refreshIntervalLabel()
    if (key === "badge") return strings.t("settings.badge." + root.badgeMode)
    if (key === "notify") return root.notifyEnabled ? strings.t("settings.on") : strings.t("settings.off")
    if (key === "notifyReviewRequests") return root.notifyReviewRequests ? strings.t("settings.on") : strings.t("settings.off")
    if (key === "notifyFailures") return root.notifyFailures ? strings.t("settings.on") : strings.t("settings.off")
    if (key === "notifyReady") return root.notifyReady ? strings.t("settings.on") : strings.t("settings.off")
    if (key === "filter") return root.filterLabel
    if (key === "pin") return root.pinned ? strings.t("settings.on") : strings.t("settings.off")
    if (key === "demoScenario") return strings.t("demo.scenario." + root.demoScenarioSetting)
    return ""
  }

  function settingsLabel(key) {
    return strings.t("settings." + root.settingsKeyName(key)).arg(root.settingsValue(key))
  }

  function settingsEnabled(key) {
    if (key === "notifyReviewRequests" || key === "notifyFailures" || key === "notifyReady")
      return root.notifyEnabled
    return true
  }

  function cycleSetting(key) {
    if (!root.settingsEnabled(key)) return
    if (key === "refresh") {
      var intervals = [30, 60, 120, 300, 600, 900, 1800, 3600]
      var nextInterval = intervals[0]
      for (var i = 0; i < intervals.length; i++) {
        if (intervals[i] > root.refreshSeconds) {
          nextInterval = intervals[i]
          break
        }
      }
      root.persistSetting("refreshIntervalSec", nextInterval)
    } else if (key === "badge") {
      var badges = ["attention", "failing", "authored", "none"]
      var badgeIndex = badges.indexOf(root.badgeMode)
      root.persistSetting("badge", badges[(badgeIndex + 1) % badges.length])
    } else if (key === "notify") {
      root.persistSetting("notify", !root.notifyEnabled)
    } else if (key === "notifyReviewRequests") {
      root.persistSetting("notifyReviewRequests", !root.notifyReviewRequests)
    } else if (key === "notifyFailures") {
      root.persistSetting("notifyFailures", !root.notifyFailures)
    } else if (key === "notifyReady") {
      root.persistSetting("notifyReady", !root.notifyReady)
    } else if (key === "filter") {
      var options = root.filterOptions
      if (options.length === 0) return
      var current = root.filterOptionIndex(root.filterKey)
      root.filterKey = options[(current + 1) % options.length].key
      root.filterCursor = (current + 1) % options.length
      root.persistFilter()
    } else if (key === "pin") {
      root.togglePin()
    } else if (key === "demoScenario") {
      var scenarios = ["default", "large-pr", "large-inbox", "enterprise", "stress"]
      var scenarioIndex = scenarios.indexOf(root.demoScenarioSetting)
      root.persistSetting("demoScenario", scenarios[(scenarioIndex + 1) % scenarios.length])
      root.data = null
      root.extras = null
      root.closeDetail()
      root.closeIssue()
      root.refresh(true)
    }
  }

  function activateSettings(index) {
    var items = root.settingsItems()
    if (index < 0 || index >= items.length) return
    root.settingsCursor = index
    root.cycleSetting(items[index])
  }

  function clearScope() {
    root.filterKey = "all"
    root.filterCursor = 0
    root.filterOpen = false
    root.persistFilter()
    if (root.focusMode) root.persistSetting("focusMode", false)
  }

  function syncFilterFromSettings() {
    var saved = String(setting("filterOwner", "") || "")
    var next = saved !== "" ? saved : "all"
    if (next !== root.filterKey) {
      root.filterKey = next
      root.filterCursor = 0
    }
    var sort = String(setting("sortBy", "status") || "status")
    if (["status", "date", "updated", "age", "clock"].indexOf(sort) < 0) sort = "status"
    if (root.sortMode !== sort) root.sortMode = sort
    var group = String(setting("groupBy", "owner") || "owner")
    if (["owner", "repo", "none"].indexOf(group) < 0) group = "owner"
    if (root.groupBy !== group) root.groupBy = group
  }

  function persistSetting(key, value) {
    var current = setting(key, "")
    var same = (Array.isArray(current) || Array.isArray(value))
      ? JSON.stringify(current) === JSON.stringify(value)
      : String(current) === String(value)
    if (same) return
    var entry = {}
    for (var name in root.settings) {
      if (name !== "id") entry[name] = root.settings[name]
    }
    entry.id = root.moduleName
    entry[key] = value
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function persistFilter() {
    root.persistSetting("filterOwner", root.filterKey === "all" ? "" : root.filterKey)
  }

  function ensureFilterValid() {
    if (root.filterKey === "all") return
    var options = Model.filterOptions(root.data)
    for (var i = 0; i < options.length; i++) {
      if (options[i].key === root.filterKey) return
    }
    root.filterKey = "all"
    root.filterCursor = 0
    root.persistFilter()
  }

  onFilterOptionsChanged: {
    if (!root.filterOpen) return
    var count = root.filterOptions.length
    if (count <= 0) {
      root.filterOpen = false
      return
    }
    if (root.filterCursor >= count) root.filterCursor = count - 1
  }

  function selectRow(pr) {
    if (!pr) return
    root.filterOpen = false
    root.settingsOpen = false
    root.openDetailFor(pr)
  }

  function notificationByThreadId(threadId) {
    if (!root.data || !root.data.inbox) return null
    var sections = ["notifications", "mentions", "assigned"]
    for (var s = 0; s < sections.length; s++) {
      var list = root.data.inbox[sections[s]] || []
      for (var i = 0; i < list.length; i++) {
        if (String(list[i].threadId || "") === String(threadId)) return list[i]
      }
    }
    return null
  }

  function startMarkReadConfirm() {
    var pr = root.selectedPr
    if (!pr || pr.inbox !== true || !pr.threadId || root.actionRunning) {
      root.showToast(strings.t("inbox.select_notification"), true)
      return
    }
    root.confirmMode = "mark-read"
    root.confirmValue = String(pr.threadId)
    root.toast = ""
    Qt.callLater(function() { root.scrollToTop() })
  }

  function inboxThreadItems() {
    if (!root.data || !root.data.inbox) return []
    var out = []
    var sections = ["notifications", "mentions", "assigned"]
    for (var s = 0; s < sections.length; s++) {
      var list = root.data.inbox[sections[s]] || []
      for (var i = 0; i < list.length; i++) {
        if (String(list[i].threadId || "") !== "") out.push(list[i])
      }
    }
    return out
  }

  function startMarkAllReadConfirm() {
    if (root.actionRunning) return
    var unread = root.inboxThreadItems().length
    if (unread <= 0) return
    root.confirmMode = "mark-all-read"
    root.confirmValue = ""
    root.toast = ""
    Qt.callLater(function() { root.scrollToTop() })
  }

  function startUnsubscribeConfirm() {
    var pr = root.selectedPr
    if (root.platformSetting === "gitlab") {
      root.showToast(strings.t("error.not_supported"), true)
      return
    }
    if (!pr || pr.inbox !== true || pr.kind !== "notification"
        || !pr.threadId || root.actionRunning) {
      root.showToast(strings.t("inbox.select_notification"), true)
      return
    }
    root.confirmMode = "unsubscribe-thread"
    root.confirmValue = String(pr.threadId)
    root.toast = ""
    Qt.callLater(function() { root.scrollToTop() })
  }

  function startUnsubscribeAllConfirm() {
    if (root.platformSetting === "gitlab") {
      root.showToast(strings.t("error.not_supported"), true)
      return
    }
    if (root.inboxThreadItems().length <= 0 || root.actionRunning) return
    root.confirmMode = "unsubscribe-all"
    root.confirmValue = ""
    root.toast = ""
    Qt.callLater(function() { root.scrollToTop() })
  }

  function removeNotificationsLocal(targetId) {
    if (!root.data || !root.data.inbox) return []
    var inbox = root.data.inbox
    var sections = ["notifications", "mentions", "assigned"]
    var totals = {
      notifications: "totalNotifications",
      mentions: "totalMentions",
      assigned: "totalAssigned"
    }
    var removed = []
    var nextInbox = {}
    for (var inboxKey in inbox) nextInbox[inboxKey] = inbox[inboxKey]
    for (var s = 0; s < sections.length; s++) {
      var section = sections[s]
      var items = inbox[section] || []
      var kept = []
      for (var i = 0; i < items.length; i++) {
        var item = items[i]
        if (targetId === "all" || String(item.threadId || "") === String(targetId)) removed.push(item)
        else kept.push(item)
      }
      nextInbox[section] = kept
      nextInbox[totals[section]] = Math.max(kept.length,
        Number(inbox[totals[section]] || 0) - (items.length - kept.length))
    }
    if (removed.length === 0) return []
    var nextData = {}
    for (var key in root.data) nextData[key] = root.data[key]
    nextData.inbox = nextInbox
    root.data = nextData
    return removed
  }

  function restoreNotificationsLocal(items) {
    if (!root.data || !root.data.inbox || !items || items.length === 0) return
    var inbox = root.data.inbox
    var sections = ["notifications", "mentions", "assigned"]
    var totals = {
      notifications: "totalNotifications",
      mentions: "totalMentions",
      assigned: "totalAssigned"
    }
    var nextInbox = {}
    for (var inboxKey in inbox) nextInbox[inboxKey] = inbox[inboxKey]
    for (var s = 0; s < sections.length; s++) {
      var section = sections[s]
      nextInbox[section] = (inbox[section] || []).slice()
    }
    var seen = {}
    for (var i = 0; i < items.length; i++) {
      var item = items[i]
      if (!item) continue
      var sectionName = item.kind === "mention" ? "mentions"
        : (item.kind === "assigned" ? "assigned" : "notifications")
      var keyId = sectionName + ":" + String(item.id || item.threadId || "")
      if (seen[keyId]) continue
      seen[keyId] = true
      nextInbox[sectionName].push(item)
    }
    for (var t = 0; t < sections.length; t++) {
      var name = sections[t]
      var list = nextInbox[name].slice().sort(function(a, b) {
        return String(b.updatedAt || "") < String(a.updatedAt || "") ? -1 : 1
      })
      nextInbox[name] = list.slice(0, 100)
      nextInbox[totals[name]] = Math.max(nextInbox[name].length, Number(inbox[totals[name]] || 0))
    }
    for (var r = 0; r < items.length; r++) {
      var restored = items[r]
      if (!restored) continue
      var totalKey = restored.kind === "mention" ? totals.mentions
        : (restored.kind === "assigned" ? totals.assigned : totals.notifications)
      nextInbox[totalKey] = Math.max(nextInbox[totalKey], nextInbox[restored.kind === "mention"
        ? "mentions" : (restored.kind === "assigned" ? "assigned" : "notifications")].length)
    }
    var nextData = {}
    for (var key in root.data) nextData[key] = root.data[key]
    nextData.inbox = nextInbox
    root.data = nextData
  }

  function undoLastRead() {
    if (!root.undoAvailable || root.undoThreadId === "" || root.actionRunning) return
    root.runAction("undo-read", ["undo-read", "--thread-id", root.undoThreadId])
  }

  function drainSelected() {
    var pr = root.selectedPr
    if (!pr || pr.inbox === true || pr.recent === true || root.actionRunning) {
      root.showToast(strings.t("docket.select_pr"), true)
      return
    }
    if (!pr.updatedAt && !pr.headSha) {
      root.showToast(strings.t("docket.select_pr"), true)
      return
    }
    root.runAction("docket-drain", [
      "docket-drain",
      "--repo", pr.repo,
      "--number", String(pr.number),
      "--updated-at", pr.updatedAt || "",
      "--head-sha", pr.headSha || ""
    ])
  }

  function restoreDrained() {
    if (root.actionRunning) return
    if (root.snoozedCount <= 0) {
      root.showToast(strings.t("docket.none"), false)
      return
    }
    root.runAction("docket-undrain", ["docket-undrain", "--all"])
  }

  function removeSelectedPrLocal(pr) {
    if (!root.data || !pr) return
    var nextData = {}
    for (var key in root.data) nextData[key] = root.data[key]
    var authored = (root.data.authored || []).filter(function(item) {
      return !(item.repo === pr.repo && item.number === pr.number)
    })
    var reviews = (root.data.reviewRequests || []).filter(function(item) {
      return !(item.repo === pr.repo && item.number === pr.number)
    })
    var removedAuthored = (root.data.authored || []).length - authored.length
    var removedReviews = (root.data.reviewRequests || []).length - reviews.length
    nextData.authored = authored
    nextData.reviewRequests = reviews
    nextData.totalAuthored = Math.max(
      authored.length,
      Number(root.data.totalAuthored || 0) - removedAuthored
    )
    nextData.totalReviewRequests = Math.max(
      reviews.length,
      Number(root.data.totalReviewRequests || 0) - removedReviews
    )
    nextData.snoozedCount = Number(root.data.snoozedCount || 0) + 1
    nextData.snoozedHidden = Number(root.data.snoozedHidden || 0) + 1
    root.data = nextData
  }

  function localSummary() {
    if (!root.detail || !root.detail.local || !root.detail.local.configured) return ""
    var local = root.detail.local
    if (!local.checkout) return strings.t("local.not_found").arg(local.root || "—")
    return strings.t("local.checkout_info")
      .arg(local.checkout)
      .arg(local.dirty ? strings.t("local.dirty") : strings.t("local.clean"))
  }

  function actionCopyRef() {
    var pr = root.actionPr()
    if (pr) root.runAction("copy-ref", ["copy-ref", "--repo", pr.repo, "--number", String(pr.number)])
  }

  function actionAskAgent() {
    var pr = root.actionPr()
    if (!pr) return
    root.runAction("agent-report", [
      "agent-report", "--repo", pr.repo, "--number", String(pr.number),
      "--format", root.agentFormatSetting, "--copy"
    ])
  }

  function startLocalConfirm(mode) {
    if (!root.detail || !root.detail.local || root.actionRunning) return
    var local = root.detail.local
    if (mode !== "local-open" && mode !== "local-checkout" && mode !== "local-worktree") return
    if (!local.checkout) {
      root.showToast(strings.t("local.not_found").arg(local.root || "—"), true)
      Qt.callLater(function() { root.scrollToTop() })
      return
    }
    if (mode === "local-checkout" || mode === "local-worktree") {
      if (String(root.detail.headRef || "") === "") {
        root.showToast(strings.t("local.no_branch"), true)
        Qt.callLater(function() { root.scrollToTop() })
        return
      }
    }
    if (mode === "local-checkout" && local.dirty) {
      root.showToast(strings.t("local.dirty_block"), true)
      Qt.callLater(function() { root.scrollToTop() })
      return
    }
    if (mode === "local-worktree" && local.worktreeExists) {
      root.showToast(strings.t("local.worktree_exists").arg(local.worktree), true)
      Qt.callLater(function() { root.scrollToTop() })
      return
    }
    root.confirmMode = mode
    root.confirmValue = mode === "local-worktree" ? local.worktree : local.checkout
    root.toast = ""
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function identityPlatform() {
    if (root.data && root.data.platform) return root.data.platform
    return root.platformSetting
  }

  function identityHost() {
    if (root.data && root.data.host) return root.data.host
    return root.hostSetting
  }

  function identityLogin() {
    if (root.data && root.data.account) return root.data.account
    return root.accountSetting
  }

  function identityShortLabel() {
    var login = root.identityLogin()
    var host = root.identityHost()
    if (login === "") return host
    var isDefault = (root.identityPlatform() === "gitlab" && host === "gitlab.com")
      || (root.identityPlatform() === "github" && host === "github.com")
    return isDefault ? "@" + login : "@" + login + "@" + host
  }

  function identityList() {
    var list = root.availableAccounts
    if (Array.isArray(list) && list.length > 0) return list
    return [{
      platform: root.identityPlatform(),
      host: root.identityHost(),
      login: root.identityLogin(),
      active: true
    }]
  }

  function currentIdentityIndex(list) {
    var platform = root.identityPlatform()
    var host = root.identityHost()
    var login = root.identityLogin()
    var fallback = -1
    for (var i = 0; i < list.length; i++) {
      var itemPlatform = list[i].platform || "github"
      if (itemPlatform !== platform || list[i].host !== host) continue
      if (root.accountSetting !== ""
          && String(list[i].login).toLowerCase() === root.accountSetting.toLowerCase()) return i
      if (root.accountSetting === "" && list[i].active === true) return i
      if (list[i].login === login && fallback < 0) fallback = i
    }
    return fallback >= 0 ? fallback : 0
  }

  function persistIdentity(platform, host, login) {
    var validPlatform = platform === "gitlab" ? "gitlab" : "github"
    var fallbackHost = validPlatform === "gitlab" ? "gitlab.com" : "github.com"
    var validHost = Model.validHost(host) || fallbackHost
    var entry = {}
    for (var name in root.settings) {
      if (name !== "id") entry[name] = root.settings[name]
    }
    entry.id = root.moduleName
    entry.platform = validPlatform
    entry.host = validHost
    entry.account = String(login || "")
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
    root.closeDetail()
    root.data = null
    root.extras = null
    root.errorCode = ""
    root.errorDetail = ""
    root.selectedId = ""
    root.toast = ""
    root.refresh(true)
  }

  function cycleIdentity() {
    var list = root.identityList()
    if (list.length <= 1) {
      root.showToast(strings.t("account.none"), false)
      return
    }
    var next = list[(root.currentIdentityIndex(list) + 1) % list.length]
    root.persistIdentity(next.platform || "github", next.host, next.login)
  }

  function openDetailFor(pr) {
    if (!pr) return
    if (pr.inbox === true && pr.type === "issue") {
      root.openIssueFor(pr)
      return
    }
    if (pr.action === true || pr.alert === true) {
      root.openResource(pr, pr.action === true ? "action" : "alert")
      return
    }
    if (pr.inbox === true || pr.recent === true) {
      root.actionOpenFor(pr)
      return
    }
    root.searchEditing = false
    root.selectedId = pr.id
    root.detailOpen = true
    root.detailKey = pr.id
    root.detailError = ""
    root.cancelConfirm()
    root.toast = ""
    root.methodIndex = 0
    root.threadCursor = 0
    if (!root.detail || root.detail.repo + "#" + root.detail.number !== pr.id) root.detail = null
    root.fetchDetail()
    Qt.callLater(function() { root.scrollToTop() })
  }

  function openIssueFor(pr) {
    if (!pr) return
    root.searchEditing = false
    root.selectedId = pr.id
    root.issueOpen = true
    root.issueKey = pr.repo + "#" + String(pr.number)
    root.issueDetail = null
    root.issueError = ""
    root.issueComposeMode = ""
    root.issueComposeText = ""
    root.cancelConfirm()
    root.fetchIssue()
    Qt.callLater(function() { root.scrollToTop() })
  }

  function closeIssue() {
    root.issueOpen = false
    root.issueKey = ""
    root.issueDetail = null
    root.issueError = ""
    root.issueLoading = false
    root.issueComposeMode = ""
    root.issueComposeText = ""
    root.cancelConfirm()
    Qt.callLater(function() { root.revealRow(root.selectedId) })
  }

  function fetchIssue() {
    var parts = String(root.issueKey || "").split("#")
    if (parts.length !== 2) return
    if (issueProc.running) return
    root.issueLoading = true
    root.issueError = ""
    var cmd = ["python3", root.helperPath]
    cmd = root.appendDemoArgs(cmd)
    cmd = cmd.concat([
      "issue-detail", "--repo", parts[0], "--number", parts[1],
      "--platform", root.platformSetting,
      "--host", root.hostSetting, "--account", root.accountSetting
    ])
    issueProc.command = cmd
    issueProc.running = true
  }

  function handleIssue(raw) {
    root.issueLoading = false
    var result = Model.parseIssue(raw)
    if (result.ok) {
      root.issueDetail = result.issue
      root.issueError = ""
    } else {
      root.issueError = result.error
    }
  }

  function startIssueCompose(mode) {
    if (!root.issueDetail || root.actionRunning) return
    root.cancelConfirm()
    root.issueComposeMode = mode
    root.issueComposeText = ""
    var content = panel.loadedContent
    if (content && content.focusIssueComposeField) Qt.callLater(function() { content.focusIssueComposeField() })
  }

  function submitIssueCompose() {
    if (!root.issueDetail || root.actionRunning || root.issueComposeMode === "") return
    var d = root.issueDetail
    var body = root.issueComposeText.trim()
    var mode = root.issueComposeMode
    if (mode === "issue-comment") {
      if (body === "") {
        root.showToast(strings.t("compose.empty"), true)
        return
      }
      root.runAction("issue-comment", [
        "issue-comment", "--repo", d.repo, "--number", String(d.number), "--body", root.issueComposeText
      ])
    } else if (mode === "issue-add-label") {
      if (body === "") {
        root.showToast(strings.t("compose.empty_value"), true)
        return
      }
      if (body.length > 50 || body.charAt(0) === "-" || /[\u0000-\u001f\u007f]/.test(body)) {
        root.showToast(strings.t("compose.invalid_label"), true)
        return
      }
      root.runAction("issue-add-label", [
        "issue-edit", "--repo", d.repo, "--number", String(d.number), "--add-label", body
      ])
    } else if (mode === "issue-add-assignee") {
      if (body === "" || body.length > 120
          || !/^(?:[A-Za-z0-9-]{1,39}(?:\/[A-Za-z0-9_.-]{1,100})?|@me|@copilot)$/.test(body)) {
        root.showToast(strings.t("compose.invalid_login"), true)
        return
      }
      root.runAction("issue-add-assignee", [
        "issue-edit", "--repo", d.repo, "--number", String(d.number), "--add-assignee", body
      ])
    }
    root.issueComposeMode = ""
    root.issueComposeText = ""
  }

  function startIssueConfirm(mode, value) {
    if (!root.issueDetail || root.actionRunning) return
    root.cancelConfirm()
    root.confirmMode = mode
    root.confirmValue = value === undefined ? "" : String(value)
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function closeDetail() {
    root.threadDetailOpen = false
    root.threadDetail = null
    root.fileDiffOpen = false
    root.fileDiffPath = ""
    root.fileDiff = null
    root.fileComposeOpen = false
    root.fileComposeText = ""
    root.detailOpen = false
    root.detailKey = ""
    root.detailRequestKey = ""
    root.detailError = ""
    root.detailLoading = false
    root.detailPending = false
    root.detail = null
    root.threadCursor = 0
    root.cancelConfirm()
    root.resetComposeState()
    Qt.callLater(function() { root.revealRow(root.selectedId) })
  }

  function fetchDetail() {
    var parts = String(root.detailKey || "").split("#")
    if (parts.length !== 2) return
    if (detailProc.running) {
      root.detailPending = true
      return
    }
    root.detailLoading = true
    root.detailError = ""
    root.detailRequestKey = root.detailKey
    var detailCmd = ["python3", root.helperPath]
    detailCmd = root.appendDemoArgs(detailCmd)
    detailCmd = detailCmd.concat([
      "detail", "--repo", parts[0], "--number", parts[1],
      "--platform", root.platformSetting,
      "--host", root.hostSetting, "--account", root.accountSetting,
      "--local-root", root.localRootSetting
    ])
    detailProc.command = detailCmd
    detailProc.running = true
  }

  function handleDetail(raw) {
    root.detailLoading = false
    var key = root.detailRequestKey
    var result = Model.parseDetail(raw)
    if (root.detailOpen && key === root.detailKey) {
      if (result.ok) {
        root.detail = result.pr
        root.detailError = ""
        root.methodIndex = 0
        root.deleteBranch = false
        var threadCount = result.pr.threads ? result.pr.threads.length : 0
        root.threadCursor = threadCount > 0
          ? Math.max(0, Math.min(root.threadCursor, threadCount - 1))
          : 0
      } else {
        root.detailError = result.error
        if (!root.detail || root.detail.repo + "#" + root.detail.number !== key) root.detail = null
      }
    }
    if (root.detailPending) {
      root.detailPending = false
      if (root.detailOpen) Qt.callLater(function() { root.fetchDetail() })
    }
  }

  function startConfirm(mode) {
    if (!root.detail || root.actionRunning) return
    if (mode === "approve" && !root.canApprove) return
    if (mode === "merge" && root.mergeReason !== "") {
      root.showToast(strings.t("merge_blocked." + root.mergeReason), true)
      return
    }
    root.confirmMode = mode
    root.deleteBranch = false
    root.autoMerge = false
    Qt.callLater(function() { root.scrollToBottom() })
  }

  function cancelConfirm() {
    root.confirmMode = ""
    root.confirmValue = ""
    root.pendingActionFailed = false
    root.deleteBranch = false
    root.autoMerge = false
  }

  function executeConfirm() {
    if (root.actionRunning || root.confirmMode === "") return
    if (root.confirmMode === "alert-dismiss" || root.confirmMode === "alert-reopen") {
      if (!root.resourcePr || root.resourcePr.alert !== true) return
      root.runAction("alert-state", [
        "alert-state", "--repo", root.resourcePr.repo,
        "--number", String(root.resourcePr.number),
        "--kind", root.resourcePr.alertKind || "dependabot",
        "--state", root.confirmMode === "alert-dismiss" ? "dismissed" : "open",
        "--confirm"
      ])
      return
    }
    if (root.confirmMode === "action-rerun" || root.confirmMode === "action-cancel") {
      if (root.pendingActionRepo === "" || root.pendingActionRunId <= 0) return
      var rerunArgs = [
        root.confirmMode,
        "--repo", root.pendingActionRepo,
        "--run-id", String(root.pendingActionRunId),
        "--confirm"
      ]
      if (root.confirmMode === "action-rerun" && root.pendingActionFailed) rerunArgs.push("--failed")
      root.runAction(root.confirmMode, rerunArgs)
      return
    }
    if (root.confirmMode === "issue-close" || root.confirmMode === "issue-reopen") {
      if (!root.issueDetail) return
      root.runAction(root.confirmMode, [
        "issue-state", "--repo", root.issueDetail.repo, "--number", String(root.issueDetail.number),
        "--state", root.confirmMode === "issue-close" ? "closed" : "open"
      ])
      return
    }
    if (root.confirmMode === "issue-remove-label" || root.confirmMode === "issue-remove-assignee") {
      if (!root.issueDetail || root.confirmValue === "") return
      var issueKind = root.confirmMode === "issue-remove-label" ? "label" : "assignee"
      root.runAction("issue-remove-" + issueKind, [
        "issue-edit", "--repo", root.issueDetail.repo, "--number", String(root.issueDetail.number),
        "--remove-" + issueKind, root.confirmValue
      ])
      return
    }
    if (root.confirmMode === "mark-read") {
      if (root.confirmValue === "") return
      root.pendingInboxThreadId = root.confirmValue
      root.runAction("mark-read", ["mark-read", "--thread-id", root.confirmValue, "--confirm"])
      return
    }
    if (root.confirmMode === "unsubscribe-thread") {
      if (root.confirmValue === "") return
      root.pendingInboxThreadId = root.confirmValue
      root.runAction("unsubscribe-thread", ["unsubscribe-thread", "--thread-id", root.confirmValue, "--confirm"])
      return
    }
    if (root.confirmMode === "unsubscribe-all") {
      root.pendingInboxThreadId = "all"
      root.runAction("unsubscribe-all", ["unsubscribe-all", "--confirm"])
      return
    }
    if (root.confirmMode === "mark-all-read") {
      root.pendingInboxThreadId = "all"
      root.runAction("mark-all-read", ["mark-all-read", "--confirm"])
      return
    }
    if (!root.detail) return
    var d = root.detail
    if (root.confirmMode === "local-open") {
      root.runAction("local-open", [
        "local-open", "--path", root.confirmValue,
        "--local-root", root.localRootSetting,
        "--editor", root.localEditorSetting, "--confirm"
      ])
      return
    }
    if (root.confirmMode === "local-checkout" || root.confirmMode === "local-worktree") {
      var localMode = root.confirmMode === "local-worktree" ? "worktree" : "checkout"
      root.runAction("local-checkout", [
        "local-checkout", "--repo", d.repo, "--number", String(d.number),
        "--branch", String(d.headRef || ""), "--mode", localMode,
        "--local-root", root.localRootSetting,
        "--editor", root.localEditorSetting, "--confirm"
      ])
      return
    }
    if (root.confirmMode === "merge") {
      if (root.mergeReason !== "") {
        root.showToast(strings.t("merge_blocked." + root.mergeReason), true)
        root.cancelConfirm()
        return
      }
      var args = ["merge", "--repo", d.repo, "--number", String(d.number), "--method", root.mergeMethod(), "--head-sha", d.headSha]
      if (root.autoMerge) args.push("--auto")
      if (root.deleteBranch) args.push("--delete-branch")
      root.runAction("merge", args)
    } else if (root.confirmMode === "close") {
      var closeArgs = ["close", "--repo", d.repo, "--number", String(d.number)]
      if (root.deleteBranch) closeArgs.push("--delete-branch")
      root.runAction("close", closeArgs)
    } else if (root.confirmMode === "approve") {
      root.runAction("approve", ["approve", "--repo", d.repo, "--number", String(d.number)])
    } else if (root.confirmMode === "unapprove") {
      root.runAction("unapprove", ["unapprove", "--repo", d.repo, "--number", String(d.number)])
    } else if (root.confirmMode.indexOf("remove-") === 0) {
      var removeKind = root.confirmMode.slice(7)
      root.runAction("remove-" + removeKind, [
        "edit", "--repo", d.repo, "--number", String(d.number),
        "--remove-" + removeKind, root.confirmValue
      ])
    } else if (root.confirmMode === "resolve-thread" || root.confirmMode === "unresolve-thread") {
      root.runAction(root.confirmMode, [
        root.confirmMode, "--thread-id", root.confirmValue,
        "--repo", d.repo, "--number", String(d.number)
      ])
    }
  }

  function actionPr() {
    if (root.detailOpen && root.detail) return root.detail
    return root.selectedPr
  }

  function actionOpenFor(pr) {
    if (pr) root.runAction("open", ["open", "--url", pr.url, "--mode", root.openMode])
  }

  function actionOpen() {
    var pr = root.actionPr()
    if (pr) root.actionOpenFor(pr)
  }

  function actionCopy() {
    var pr = root.actionPr()
    if (pr) root.runAction("copy", ["copy", "--url", pr.url])
  }

  function runAction(kind, args) {
    if (root.actionRunning) return
    if (kind !== "open" && kind !== "copy") root.confirmMode = ""
    root.actionRunning = true
    root.actionKind = kind
    var actionCmd = ["python3", root.helperPath]
    if (root.demoMode) actionCmd.push("--demo")
    actionProc.command = actionCmd.concat(args).concat([
      "--platform", root.platformSetting,
      "--host", root.hostSetting, "--account", root.accountSetting
    ])
    actionProc.running = true
  }

  function handleAction(raw) {
    root.actionRunning = false
    var kind = root.actionKind
    var result = Model.parseAction(raw)
    if (!result.ok) {
      var message = strings.t("error." + result.error)
      if (result.message) message += " — " + result.message
      root.showToast(message, true)
      if (kind === "resolve-thread" || kind === "unresolve-thread" || kind === "reply-thread") {
        root.cancelConfirm()
        root.resetComposeState()
        root.detailLoading = false
        root.fetchDetail()
      }
      if (kind === "mark-read" || kind === "mark-all-read" || kind === "unsubscribe-thread"
          || kind === "undo-read" || kind === "local-open" || kind === "local-checkout"
          || kind === "action-rerun" || kind === "action-cancel" || kind === "alert-state"
          || kind.indexOf("issue-") === 0) {
        root.cancelConfirm()
      }
      if (kind === "inline-comment" || kind === "dismiss-review" || kind === "approve") {
        root.detailLoading = false
        root.fetchDetail()
      }
      return
    }
    if (kind === "open") return
    if (kind === "copy") {
      root.showToast(strings.t("pr.copied"), false)
      return
    }
    if (kind === "copy-ref") {
      root.showToast(strings.t("pr.copied_ref"), false)
      return
    }
    if (kind === "agent-report") {
      root.showToast(strings.t("toast.agent_copied"), false)
      return
    }
    if (kind === "local-open") {
      root.cancelConfirm()
      root.showToast(strings.t("toast.local_opened"), false)
      return
    }
    if (kind === "local-checkout") {
      root.cancelConfirm()
      var localPath = result.path || ""
      if (result.mode === "worktree") {
        root.showToast(strings.t("toast.local_worktree_created").arg(localPath), false)
      } else {
        root.showToast(strings.t("toast.local_checked_out").arg(localPath), false)
      }
      return
    }
    if (kind === "docket-drain") {
      var drainTarget = root.selectedPr
      root.removeSelectedPrLocal(drainTarget)
      if (drainTarget) {
        root.showToast(strings.t("toast.snoozed")
          .arg(drainTarget.repo)
          .arg(Commons.I18n.formatNumber(drainTarget.number)), false)
      }
      return
    }
    if (kind === "docket-undrain") {
      root.showToast(strings.t("toast.docket_restored"), false)
      root.refresh(true)
      return
    }
    if (kind === "mark-read" || kind === "mark-all-read") {
      var targetId = root.pendingInboxThreadId || "all"
      var removed = root.removeNotificationsLocal(targetId)
      root.pendingInboxThreadId = ""
      root.cancelConfirm()
      if (removed.length > 0) {
        root.undoItems = removed
        root.undoThreadId = targetId
        root.undoAvailable = true
        undoTimer.restart()
      }
      var readMessage = targetId === "all"
        ? strings.t("toast.notifications_read").arg(Commons.I18n.formatNumber(removed.length))
        : strings.t("toast.notification_read")
      if (removed.length > 0) readMessage += " · " + strings.t("toast.undo_hint")
      root.showToast(readMessage, false)
      return
    }
    if (kind === "action-rerun" || kind === "action-cancel") {
      var rerunFailed = root.pendingActionFailed
      root.cancelConfirm()
      root.showToast(strings.t(kind === "action-rerun"
        ? (rerunFailed ? "toast.action_rerun_failed" : "toast.action_rerun") : "toast.action_cancel"), false)
      root.fetchExtras(true)
      if (root.resourceOpen && root.resourceKind === "action") root.fetchActionDetail()
      return
    }
    if (kind === "alert-state") {
      root.cancelConfirm()
      root.showToast(strings.t("toast.alert_updated"), false)
      root.closeResource()
      root.fetchExtras(true)
      return
    }
    if (kind === "issue-comment" || kind === "issue-add-label" || kind === "issue-add-assignee"
        || kind === "issue-remove-label" || kind === "issue-remove-assignee"
        || kind === "issue-close" || kind === "issue-reopen") {
      root.cancelConfirm()
      var issueTarget = root.issueDetail
      if (issueTarget) {
        var issueToastKey = {
          "issue-comment": "issue_commented",
          "issue-add-label": "issue_label_added",
          "issue-add-assignee": "issue_assignee_added",
          "issue-remove-label": "issue_label_removed",
          "issue-remove-assignee": "issue_assignee_removed",
          "issue-close": "issue_closed",
          "issue-reopen": "issue_reopened"
        }[kind]
        if (issueToastKey) {
          root.showToast(strings.t("toast." + issueToastKey)
            .arg(issueTarget.repo)
            .arg(Commons.I18n.formatNumber(issueTarget.number)), false)
        }
      }
      root.issueLoading = false
      root.fetchIssue()
      root.refresh(true)
      return
    }
    if (kind === "unsubscribe-thread" || kind === "unsubscribe-all") {
      var mutedId = root.pendingInboxThreadId || (kind === "unsubscribe-all" ? "all" : "")
      var mutedRemoved = root.removeNotificationsLocal(mutedId)
      root.pendingInboxThreadId = ""
      root.cancelConfirm()
      if (mutedRemoved.length > 0) {
        root.undoItems = mutedRemoved
        root.undoThreadId = mutedId
        root.undoAvailable = true
        undoTimer.restart()
      }
      root.showToast((kind === "unsubscribe-all" ? strings.t("toast.notifications_muted") : strings.t("toast.notification_muted"))
        + (mutedRemoved.length > 0 ? " · " + strings.t("toast.undo_hint") : ""), false)
      return
    }
    if (kind === "undo-read") {
      var restoreTarget = root.undoThreadId
      var restoredItems = root.undoItems || []
      root.restoreNotificationsLocal(restoredItems)
      root.undoAvailable = false
      root.undoItems = []
      root.undoThreadId = ""
      undoTimer.stop()
      root.cancelConfirm()
      root.showToast(restoreTarget === "all"
        ? strings.t("toast.notifications_restored").arg(Commons.I18n.formatNumber(restoredItems.length))
        : strings.t("toast.notification_restored"), false)
      return
    }
    if (kind === "comment" || kind === "request-changes") {
      var reviewTarget = root.detail
      if (reviewTarget) {
        var reviewLabel = kind === "comment"
          ? strings.t("toast.commented").arg(reviewTarget.repo).arg(Commons.I18n.formatNumber(reviewTarget.number))
          : strings.t("toast.changes_requested").arg(reviewTarget.repo).arg(Commons.I18n.formatNumber(reviewTarget.number))
        root.showToast(reviewLabel, false)
      }
      root.cancelConfirm()
      root.resetComposeState()
      root.detailLoading = false
      root.fetchDetail()
      root.refresh(true)
      return
    }
    var quickKeys = {
      "edit-title": "title_edited",
      "edit-body": "body_edited",
      "reopen": "reopened",
      "ready": "ready",
      "draft": "drafted",
      "add-label": "label_added",
      "remove-label": "label_removed",
      "add-assignee": "assignee_added",
      "remove-assignee": "assignee_removed",
      "add-reviewer": "reviewer_added",
      "remove-reviewer": "reviewer_removed",
      "resolve-thread": "thread_resolved",
      "unresolve-thread": "thread_reopened",
      "reply-thread": "thread_replied",
      "inline-comment": "inline_commented",
      "dismiss-review": "review_dismissed"
    }
    if (quickKeys[kind]) {
      var quickTarget = root.detail
      if (quickTarget) {
        root.showToast(strings.t("toast." + quickKeys[kind]).arg(quickTarget.repo).arg(Commons.I18n.formatNumber(quickTarget.number)), false)
      }
      if (kind === "inline-comment") root.closeFileDiff()
      root.cancelConfirm()
      root.resetComposeState()
      root.detailLoading = false
      root.fetchDetail()
      root.refresh(true)
      return
    }
    var target = root.detail
    if (target) {
      var label = ""
      if (kind === "merge") {
        var mergeKey = result.queued === true ? "toast.merge_queued" : "toast.merged"
        label = strings.t(mergeKey).arg(target.repo).arg(Commons.I18n.formatNumber(target.number))
      }
      else if (kind === "close") label = strings.t("toast.closed").arg(target.repo).arg(Commons.I18n.formatNumber(target.number))
      else if (kind === "approve") label = strings.t("toast.approved").arg(target.repo).arg(Commons.I18n.formatNumber(target.number))
      else if (kind === "unapprove") label = strings.t("toast.unapproved").arg(target.repo).arg(Commons.I18n.formatNumber(target.number))
      if (label !== "") root.showToast(label, false)
    }
    root.cancelConfirm()
    if (kind === "approve" || kind === "unapprove") {
      root.detailLoading = false
      root.fetchDetail()
      root.refresh(true)
    } else {
      root.closeDetail()
      root.refresh(true)
    }
  }

  function showToast(message, isError) {
    root.toast = String(message || "")
    root.toastError = isError === true
    toastTimer.restart()
  }

  // ---- Timers and processes ----------------------------------------------

  Timer {
    id: refreshTimer
    interval: root.refreshSeconds * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh(false)
  }

  onRefreshSecondsChanged: refreshTimer.restart()

  Timer {
    id: toastTimer
    interval: 4500
    repeat: false
    onTriggered: root.toast = ""
  }

  Timer {
    id: undoTimer
    interval: 8000
    repeat: false
    onTriggered: {
      root.undoAvailable = false
      root.undoItems = []
      root.undoThreadId = ""
    }
  }

  Timer {
    id: retryTimer
    interval: 1000
    repeat: true
    running: root.retrySeconds > 0
    onTriggered: {
      if (root.retrySeconds > 0) root.retrySeconds -= 1
      if (root.retrySeconds === 0 && !root.loading) root.refresh(false)
    }
  }

  Process {
    id: listProc
    running: false
    stdout: StdioCollector { id: listOut }
    onExited: function(exitCode) {
      root.handleList(exitCode === 0 ? listOut.text : "")
    }
  }

  Process {
    id: detailProc
    running: false
    stdout: StdioCollector { id: detailOut }
    onExited: function(exitCode) {
      root.handleDetail(exitCode === 0 ? detailOut.text : "")
    }
  }

  Process {
    id: extrasProc
    running: false
    stdout: StdioCollector { id: extrasOut }
    onExited: function(exitCode) {
      root.handleExtras(exitCode === 0 ? extrasOut.text : "")
    }
  }

  Process {
    id: issueProc
    running: false
    stdout: StdioCollector { id: issueOut }
    onExited: function(exitCode) {
      root.handleIssue(exitCode === 0 ? issueOut.text : "")
    }
  }

  Process {
    id: threadDetailProc
    running: false
    stdout: StdioCollector { id: threadDetailOut }
    onExited: function(exitCode) {
      root.handleThreadDetail(exitCode === 0 ? threadDetailOut.text : "")
    }
  }

  Process {
    id: actionDetailProc
    running: false
    stdout: StdioCollector { id: actionDetailOut }
    onExited: function(exitCode) {
      root.handleActionDetail(exitCode === 0 ? actionDetailOut.text : "")
    }
  }

  Process {
    id: fileDiffProc
    running: false
    stdout: StdioCollector { id: fileDiffOut }
    onExited: function(exitCode) {
      root.handleFileDiff(exitCode === 0 ? fileDiffOut.text : "")
    }
  }

  Process {
    id: actionProc
    running: false
    stdout: StdioCollector { id: actionOut }
    onExited: function(exitCode) {
      root.handleAction(exitCode === 0 ? actionOut.text : "")
    }
  }

  ShellIpc {
    target: root.ipcTarget

    function open(): void { root.openFromHotkey() }
    function close(): void { root.close() }
    function show(): void { root.openFromHotkey() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): void { root.refresh(true) }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(640))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(660))

    content: PanelKeyCatcher {
      id: keyCatcher
      objectName: "prKeyCatcher"
      implicitHeight: mainColumn.implicitHeight
      anchors.fill: parent
      blocked: root.searchEditing || root.composeEditing

      function scrollToTop() {
        flick.contentY = 0
      }

      function scrollToBottom() {
        flick.contentY = Math.max(0, flick.contentHeight - flick.height)
      }

      function focusSearchField() {
        searchField.forceActiveFocus()
        searchField.selectAll()
      }

      function resetSearchField() {
        searchField.text = ""
      }

      function focusIssueComposeField() {
        issueComposeField.forceActiveFocus()
      }

      function setIssueComposeText(value) {
        issueComposeField.text = value
        root.issueComposeText = value
      }

      function focusFileComposeField() {
        fileComposeArea.forceActiveFocus()
      }

      function focusComposeField() {
        if (root.composeMultiline()) {
          composeArea.text = root.composeText
          composeArea.forceActiveFocus()
        } else {
          composeField.text = root.composeText
          composeField.forceActiveFocus()
          composeField.selectAll()
        }
      }

      function resetComposeField() {
        composeField.text = ""
        composeArea.text = ""
      }

      function revealRow(id) {
        var index = Model.rowIndex(root.rowsData, id)
        if (index < 0) return
        var item = rowsRepeater.itemAt(index)
        if (!item) return
        var top = item.y
        var bottom = item.y + item.height
        if (top < flick.contentY) flick.contentY = top
        else if (bottom > flick.contentY + flick.height) flick.contentY = bottom - flick.height
      }

      onMoveRequested: function(dx, dy) {
        if (root.resourceOpen || root.threadDetailOpen) return
        if (root.fileDiffOpen) {
          if (!root.fileComposeOpen && dy !== 0) root.moveFileDiffCursor(dy)
          return
        }
        if (root.issueOpen) return
        if (root.settingsOpen) {
          if (dy !== 0) root.moveSettings(dy)
          return
        }
        if (root.filterOpen) {
          if (dy !== 0) root.moveFilter(dy)
          return
        }
        if (root.detailOpen) {
          if (root.confirmMode === "merge" && dx !== 0) root.cycleMethod(dx)
          else if (root.confirmMode === "" && dy !== 0) root.moveThreadCursor(dy)
          // PanelKeyCatcher maps plain "l"/Right to horizontal move; in detail
          // dx > 0 means open the local checkout.
          else if (root.confirmMode === "" && dx > 0) root.startLocalConfirm("local-open")
          else if (dx < 0 && root.confirmMode === "") root.closeDetail()
          return
        }
        if (dy !== 0) root.moveSelection(dy)
      }
      onActivateRequested: function(modifiers) {
        if (root.resourceOpen || root.threadDetailOpen) return
        if (root.fileDiffOpen) {
          if (!root.fileComposeOpen) root.startFileCompose()
          return
        }
        if (root.settingsOpen) {
          root.activateSettings(root.settingsCursor)
          return
        }
        if (root.filterOpen) {
          root.applyFilter(root.filterCursor)
          return
        }
        if (root.confirmMode !== "") {
          root.executeConfirm()
          return
        }
        if (root.detailOpen || root.issueOpen) return
        root.openDetailFor(root.selectedPr)
      }
      onDeleteRequested: function() {
        if (root.resourceOpen || root.fileDiffOpen || root.threadDetailOpen) return
        if (root.filterOpen || root.settingsOpen || root.issueOpen) {
          if (root.issueOpen && root.confirmMode === "" && root.issueDetail) {
            root.startIssueConfirm(root.issueDetail.state === "CLOSED" ? "issue-reopen" : "issue-close")
          }
          return
        }
        if (!root.detailOpen) {
          if (root.confirmMode === "") root.startActionConfirm("action-cancel")
          return
        }
        if (root.confirmMode === "close") root.executeConfirm()
        else root.startConfirm("close")
      }
      onTextKey: function(t, modifiers) {
        if (root.threadDetailOpen) {
          if (t === "r" || t === "R") {
            var refreshId = root.threadDetail && root.threadDetail.id
              ? root.threadDetail.id
              : (root.selectedThread ? root.selectedThread.id : "")
            if (refreshId) root.fetchThreadDetail(refreshId)
          } else if (t === "s" || t === "S") {
            root.threadDetailResolve()
          } else if (t === "y" || t === "Y") {
            root.threadDetailReply()
          } else if (t === "o" || t === "O") {
            root.threadDetailOpenPr()
          } else if (t === "c" || t === "C") {
            root.threadDetailCopyLink()
          } else if (t === "v" || t === "V") {
            root.closeThreadDetail()
          }
          return
        }
        if (root.resourceOpen) {
          if (root.confirmMode !== "") return
          if (t === "o" || t === "O") {
            if (root.resourcePr) root.openUrl(root.resourcePr.url)
          } else if (root.resourceKind === "alert" && (t === "d" || t === "D")) {
            root.startAlertConfirm("dismissed")
          } else if (root.resourceKind === "alert" && (t === "u" || t === "U")) {
            root.startAlertConfirm("open")
          } else if (root.resourceKind === "action" && (t === "f" || t === "F")) {
            root.startResourceRerunFailed()
          } else if (root.resourceKind === "action" && (t === "r" || t === "R")) {
            root.fetchActionDetail()
          }
          return
        }
        if (root.fileDiffOpen) {
          if (root.fileComposeOpen) return
          if (t === "c" || t === "C" || t === "i" || t === "I") root.startFileCompose()
          else if (t === "J") root.moveFileDiffCursor(1, true)
          else if (t === "K") root.moveFileDiffCursor(-1, true)
          else if (t === "r" || t === "R") root.fetchFileDiff()
          return
        }
        if (root.settingsOpen) {
          if (t === "," || t === ".") root.settingsOpen = false
          return
        }
        if (root.insightsOpen) {
          if (t === "v" || t === "V") root.insightsOpen = false
          else if (t === "r" || t === "R") root.fetchExtras(true)
          return
        }
        if (root.filterOpen) {
          if (t === "F") root.toggleFocusMode()
          return
        }
        if (root.issueOpen) {
          if (root.confirmMode !== "") return
          if (t === "o" || t === "O") {
            if (root.issueDetail) root.actionOpenFor(root.issueDetail)
          } else if (t === "c" || t === "C") {
            root.startIssueCompose("issue-comment")
          } else if (t === "E" || t === "e") {
            root.startIssueCompose("issue-add-label")
          } else if (t === "r" || t === "R") {
            root.refresh(true)
            root.fetchIssue()
          }
          return
        }
        if (root.detailOpen) {
          if (root.confirmMode !== "") {
            if (t === "d" || t === "D") {
              if (root.confirmMode === "close" || root.confirmMode === "merge") root.deleteBranch = !root.deleteBranch
            } else if (t === "t" || t === "T") {
              if (root.confirmMode === "merge") root.autoMerge = !root.autoMerge
            } else if ((t === "m" || t === "M") && root.confirmMode === "merge") {
              root.executeConfirm()
            } else if ((t === "a" || t === "A") && root.confirmMode === "approve") {
              root.executeConfirm()
            }
            return
          }
          if (t === "o" || t === "O") root.actionOpen()
          else if (t === "c") root.actionCopy()
          else if (t === ",") root.toggleSettings()
          else if (t === "p" || t === "P") root.togglePin()
          else if (t === "g") root.actionCopyRef()
          else if (t === "i") root.actionAskAgent()
          else if (t === "l") root.startLocalConfirm("local-open")
          else if (t === "L") root.startLocalConfirm("local-checkout")
          else if (t === "w" || t === "W") root.startLocalConfirm("local-worktree")
          else if (t === "a" || t === "A") root.startConfirm("approve")
          else if (t === "C") root.startCompose("comment")
          else if (t === "R") root.startCompose("request-changes")
          else if (t === "T") root.startCompose("edit-title")
          else if (t === "B") root.startCompose("edit-body")
          else if (t === "E") root.startCompose("manage")
          else if (t === "I") root.openFileDiff(root.inlineFileIndex)
          else if (t === "s" || t === "S") root.startThreadResolve()
          else if (t === "v" || t === "V") {
            if (root.selectedThread) root.openThreadDetail(root.selectedThread)
          }
          else if (t === "y" || t === "Y") root.startCompose("reply-thread")
          else if (t === "m" || t === "M") root.startConfirm("merge")
          else if (t === "f") root.toggleFilter()
          else if (t === "F") root.toggleFocusMode()
          else if (t === "/") root.openSearch()
          else if (t === "r" || t === "R") root.refresh(true)
        } else {
          if (root.confirmMode !== "") {
            if ((t === "m" || t === "M") && (root.confirmMode === "mark-read" || root.confirmMode === "mark-all-read")) {
              root.executeConfirm()
            }
            return
          }
          if (t === "A" && root.selectedPr && root.selectedPr.action === true) {
            root.startActionConfirm("action-rerun")
          } else if (t === "v" || t === "V") {
            root.insightsOpen = !root.insightsOpen
          } else if (t === "o" || t === "O") root.actionOpen()
          else if (t === "c" || t === "C") root.actionCopy()
          else if (t === ",") root.toggleSettings()
          else if (t === "p" || t === "P") root.togglePin()
          else if (t === "/") root.openSearch()
          else if (t === "f") root.toggleFilter()
          else if (t === "F") root.toggleFocusMode()
          else if (t === "s" || t === "S") root.toggleSort()
          else if (t === "g" || t === "G") root.toggleGroup()
          else if (t === "y" || t === "Y") root.cycleInboxReason()
          else if (t === "t" || t === "T") root.cycleInboxType()
          else if (t === "m") root.startMarkReadConfirm()
          else if (t === "M") root.startMarkAllReadConfirm()
          else if (t === "u") root.undoLastRead()
          else if (t === "U") root.startUnsubscribeConfirm()
          else if (t === "b" || t === "B") root.startUnsubscribeAllConfirm()
          else if (t === "z") root.drainSelected()
          else if (t === "Z") root.restoreDrained()
          else if (t === "r" || t === "R") root.refresh(true)
        }
      }
      onCloseRequested: function() {
        if (root.threadDetailOpen) { root.closeThreadDetail(); return }
        if (root.resourceOpen) {
          if (root.confirmMode !== "") root.cancelConfirm()
          else root.closeResource()
          return
        }
        if (root.fileDiffOpen) {
          if (root.fileComposeOpen) {
            root.fileComposeOpen = false
            root.fileComposeText = ""
          } else {
            root.closeFileDiff()
          }
          return
        }
        if (root.composeMode !== "") { root.cancelCompose(); return }
        if (root.searchEditing) { root.finishSearchEdit(); return }
        if (root.settingsOpen) { root.settingsOpen = false; return }
        if (root.insightsOpen) { root.insightsOpen = false; return }
        if (root.filterOpen) { root.filterOpen = false; return }
        if (root.confirmMode !== "") { root.cancelConfirm(); return }
        if (root.issueOpen) { root.closeIssue(); return }
        if (root.detailOpen) { root.closeDetail(); return }
        if (root.searchQuery.trim() !== "") { root.clearSearch(); return }
        root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: mainColumn
          width: flick.width
          spacing: Style.space(12)

          // ---- Header -----------------------------------------------------
          Column {
            id: header
            objectName: "prHeader"
            width: parent.width
            spacing: Style.space(8)

            Item {
              width: parent.width
              height: headerTitleRow.implicitHeight

              Row {
                id: headerTitleRow
                objectName: "prHeaderTitleRow"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(10)

                Text {
                  id: headerIcon
                  textFormat: Text.PlainText
                  text: root.barIcon
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.display
                  anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                  width: Math.max(0, headerTitleRow.width - headerIcon.width - headerTitleRow.spacing)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: strings.t("header.title")
                    elide: Text.ElideRight
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.title
                    font.bold: true
                  }
                  Text {
                    width: parent.width
                    visible: text !== ""
                    textFormat: Text.PlainText
                    text: root.updatedLine()
                    elide: Text.ElideRight
                    color: root.dimForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }
                }
              }
            }

            Item {
              width: parent.width
              height: headerActions.implicitHeight

              Row {
                id: headerActions
                objectName: "prHeaderActions"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                readonly property real actionHeight: Math.max(
                  accountButton.implicitHeight,
                  searchButton.implicitHeight,
                  filterButton.implicitHeight,
                  sortButton.implicitHeight,
                  settingsButton.implicitHeight,
                  refreshButton.implicitHeight)
                readonly property real actionsWidth: accountButton.implicitWidth
                  + searchButton.implicitWidth
                  + filterButton.implicitWidth
                  + sortButton.implicitWidth
                  + settingsButton.implicitWidth
                  + refreshButton.implicitWidth
                readonly property real actionSpacing: Style.space(6)
                readonly property real buttonExtra: Math.max(0, (width - actionSpacing * 5 - actionsWidth) / 6)
                spacing: actionSpacing

                Button {
                  id: accountButton
                  text: root.identityShortLabel()
                  tooltipText: strings.t("account.tooltip").arg(root.identityShortLabel())
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("account.tooltip").arg(root.identityShortLabel())
                  fontSize: Style.font.bodySmall
                  width: implicitWidth + headerActions.buttonExtra
                  height: headerActions.actionHeight
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: root.identityList().length > 1
                  opacity: enabled ? 1 : 0.78
                  onClicked: root.cycleIdentity()
                }
                Button {
                  id: searchButton
                  iconText: "󰍉"
                  tooltipText: strings.t("search.button")
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("search.button")
                  selected: root.searchEditing || root.searchQuery.trim() !== ""
                  width: implicitWidth + headerActions.buttonExtra
                  height: headerActions.actionHeight
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.openSearch()
                }
                Button {
                  id: filterButton
                  text: strings.t("filter.button").arg(root.filterLabel)
                  selected: root.filterOpen
                  fontSize: Style.font.bodySmall
                  width: implicitWidth + headerActions.buttonExtra
                  height: headerActions.actionHeight
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("filter.button").arg(root.filterLabel)
                  onClicked: root.toggleFilter()
                }
                Button {
                  id: sortButton
                  text: strings.t("sort." + root.sortMode)
                  fontSize: Style.font.bodySmall
                  width: implicitWidth + headerActions.buttonExtra
                  height: headerActions.actionHeight
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("sort." + root.sortMode)
                  onClicked: root.toggleSort()
                }
                Button {
                  id: settingsButton
                  iconText: "󰒓"
                  tooltipText: strings.t("settings.button")
                  selected: root.settingsOpen
                  width: implicitWidth + headerActions.buttonExtra
                  height: headerActions.actionHeight
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("settings.button")
                  onClicked: root.toggleSettings()
                }
                Button {
                  id: refreshButton
                  iconText: "󰑓"
                  iconSpinning: root.loading
                  tooltipText: strings.t("header.refresh")
                  width: implicitWidth + headerActions.buttonExtra
                  height: headerActions.actionHeight
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("header.refresh")
                  onClicked: root.refresh(true)
                }
              }
            }
          }

          // ---- Live search -------------------------------------------------
          Item {
            visible: root.searchEditing || root.searchQuery.trim() !== ""
            width: parent.width
            height: visible ? searchRow.implicitHeight : 0

            Row {
              id: searchRow
              anchors.left: parent.left
              anchors.right: parent.right
              spacing: Style.space(6)

              TextField {
                id: searchField
                width: Math.max(0, searchRow.width - clearSearchButton.width - Style.space(6))
                placeholderText: strings.t("search.placeholder")
                foreground: root.contentForeground
                font.family: root.contentFontFamily
                onTextChanged: {
                  if (root.searchQuery !== text) root.searchQuery = text
                }
                onActiveFocusChanged: {
                  if (activeFocus && !root.searchEditing) root.searchEditing = true
                }
                Keys.onPressed: function(event) {
                  if (event.key === Qt.Key_Escape) {
                    if (searchField.text !== "") {
                      searchField.text = ""
                      root.searchQuery = ""
                    } else {
                      root.finishSearchEdit()
                    }
                    event.accepted = true
                  } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.finishSearchEdit()
                    event.accepted = true
                  }
                }
              }

              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                id: clearSearchButton
                iconText: "✕"
                tooltipText: strings.t("search.clear")
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                onClicked: {
                  searchField.text = ""
                  root.searchQuery = ""
                  if (root.searchEditing) root.focusSearchField()
                }
              }
            }
          }

          // ---- Error state -------------------------------------------------
          Rectangle {
            visible: root.errorCode !== "" || (root.data !== null && root.data.partial === true)
            width: parent.width
            height: errorColumn.implicitHeight + Style.space(16)
            radius: Style.cornerRadius
            color: Util.alpha(root.urgentColor, 0.12)

            Column {
              id: errorColumn
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.errorCode !== "" || (root.data !== null && root.data.partial === true) ? root.errorLineText() : ""
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.data !== null && root.lastSuccessMs > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.lastSuccessMs > 0 ? strings.t("header.updated").arg(root.ageText(new Date(root.lastSuccessMs).toISOString())) : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          // ---- List view ---------------------------------------------------
          Column {
            id: listColumn
            visible: !root.detailOpen && !root.issueOpen
            width: parent.width
            spacing: Style.space(4)

            Rectangle {
              visible: !root.detailOpen && !root.issueOpen && (root.confirmMode === "mark-read"
                || root.confirmMode === "mark-all-read"
                || root.confirmMode === "unsubscribe-thread"
                || root.confirmMode === "unsubscribe-all"
                || root.confirmMode === "action-rerun"
                || root.confirmMode === "action-cancel")
              width: parent.width
              height: listConfirmColumn.implicitHeight + Style.space(20)
              radius: Style.cornerRadius
              color: Util.alpha(root.accentColor, 0.12)
              border.width: 1
              border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

              Column {
                id: listConfirmColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(12)
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.confirmText()
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }

                Flow {
                  width: parent.width
                  spacing: Style.space(6)

                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("confirm.button")
                    selected: true
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.executeConfirm()
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("confirm.cancel")
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.cancelConfirm()
                  }
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.confirmHint()
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }
            }

            Repeater {
              id: rowsRepeater
              model: root.rowsData

              Item {
                id: rowRoot
                required property var modelData
                required property int index
                width: listColumn.width
                height: modelData.type === "section"
                  ? Style.space(30)
                  : (modelData.type === "group" ? Style.space(26) : prCard.implicitHeight)

                Item {
                  visible: modelData.type === "section"
                  width: parent.width
                  height: parent.height

                  Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(6)

                    Text {
                      textFormat: Text.PlainText
                      text: modelData.type === "section" ? strings.t(modelData.titleKey).toUpperCase() : ""
                      color: (modelData.key === "review" || modelData.key === "recent"
                        || modelData.key === "notifications"
                        || modelData.key === "mentions" || modelData.key === "assigned"
                        || modelData.key === "actions" || modelData.key === "alerts")
                        ? Style.selectedStateColor(root.contentForeground, root.accentColor)
                        : root.dimForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.caption
                      font.bold: true
                      font.letterSpacing: 1
                    }
                  }

                  Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: sectionCount.implicitWidth + Style.space(12)
                    height: sectionCount.implicitHeight + Style.space(4)
                    radius: height / 2
                    color: Util.alpha(root.contentForeground, 0.10)

                    Text {
                      id: sectionCount
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: modelData.type === "section" ? Commons.I18n.formatNumber(modelData.count) : ""
                      color: root.dimForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.caption
                    }
                  }
                }

                Item {
                  visible: modelData.type === "group"
                  width: parent.width
                  height: parent.height

                  Item {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(10)
                    anchors.right: groupCountPill.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    height: groupLabel.implicitHeight

                    Text {
                      id: groupLabel
                      textFormat: Text.PlainText
                      width: parent.width
                      elide: Text.ElideRight
                      text: modelData.type === "group" ? modelData.label : ""
                      color: root.contentForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                    }
                  }

                  Rectangle {
                    id: groupCountPill
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(10)
                    anchors.verticalCenter: parent.verticalCenter
                    width: groupCountText.implicitWidth + Style.space(10)
                    height: groupCountText.implicitHeight + Style.space(2)
                    radius: height / 2
                    color: Util.alpha(root.contentForeground, 0.08)

                    Text {
                      id: groupCountText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: modelData.type === "group" ? Commons.I18n.formatNumber(modelData.count) : ""
                      color: root.dimForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.caption
                    }
                  }
                }

                Rectangle {
                  id: prCard
                  visible: modelData.type === "pr"
                  width: parent.width
                  implicitHeight: prContent.implicitHeight + Style.space(16)
                  height: implicitHeight
                  radius: Style.cornerRadius
                  Accessible.role: Accessible.ListItem
                  Accessible.name: modelData.pr
                    ? modelData.pr.repo + "#" + Commons.I18n.formatNumber(modelData.pr.number)
                      + " " + modelData.pr.title + " · " + root.statusText(modelData.pr)
                    : ""
                  Accessible.description: modelData.pr ? root.prMeta(modelData.pr) : ""
                  color: root.selectedId === modelData.key
                    ? Style.selectedFillFor(root.contentForeground, root.accentColor)
                    : (rowMouse.containsMouse ? Style.hoverFillFor(root.contentForeground, root.accentColor) : "transparent")
                  opacity: modelData.pr && modelData.pr.isDraft ? 0.62 : 1

                  MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectRow(modelData.pr)
                  }

                  Item {
                    id: prContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(10)
                    anchors.rightMargin: Style.space(10)
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: innerRow.implicitHeight

                    Rectangle {
                      id: statusDot
                      width: Style.space(8)
                      height: width
                      radius: width / 2
                      anchors.left: parent.left
                      anchors.verticalCenter: parent.verticalCenter
                      color: root.statusColor(modelData.pr ? modelData.pr.status : "none")
                    }

                    Column {
                      id: innerRow
                      anchors.left: statusDot.right
                      anchors.leftMargin: Style.space(10)
                      anchors.right: rightColumn.left
                      anchors.rightMargin: Style.space(10)
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: Style.space(2)

                      Text {
                        textFormat: Text.PlainText
                        width: parent.width
                        elide: Text.ElideRight
                        text: modelData.pr ? modelData.pr.title : ""
                        color: root.contentForeground
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.body
                        font.bold: modelData.section === "review"
                      }
                      Text {
                        textFormat: Text.PlainText
                        width: parent.width
                        elide: Text.ElideRight
                        text: modelData.pr ? root.prMeta(modelData.pr, modelData.section) : ""
                        color: root.dimForeground
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                    }

                    Column {
                      id: rightColumn
                      width: Math.max(statusValue.implicitWidth, ageValue.implicitWidth)
                      anchors.right: parent.right
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: Style.space(2)

                      Text {
                        id: statusValue
                        textFormat: Text.PlainText
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        text: modelData.pr ? root.statusText(modelData.pr) : ""
                        color: root.statusTextColor(modelData.pr ? modelData.pr.status : "none")
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                      Text {
                        id: ageValue
                        textFormat: Text.PlainText
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        text: modelData.pr ? root.ageText(modelData.pr.updatedAt) : ""
                        color: root.dimForeground
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.caption
                      }
                    }
                  }
                }
              }
            }

            Item {
              visible: !root.detailOpen && !root.issueOpen && root.rowsData.length === 0 && !(root.errorCode !== "" && !root.data)
              width: parent.width
              height: Math.max(Style.space(170), emptyColumn.implicitHeight + Style.space(40))

              Column {
                id: emptyColumn
                anchors.centerIn: parent
                width: Math.min(parent.width, Style.space(420))
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: root.loading && !root.data ? "󰑓" : "󰓂"
                  color: root.accentColor
                  opacity: 0.85
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.display
                }
                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.WordWrap
                  text: root.loading && !root.data
                    ? strings.t("bar.loading")
                    : (root.searchQuery.trim() !== "" && root.data !== null
                      ? strings.t("empty.search_title")
                      : (root.scopeRestricted && root.data !== null
                        ? strings.t("empty.filtered_title")
                        : strings.t("empty.title")))
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.subtitle
                  font.bold: true
                }
                Text {
                  visible: !root.loading && root.data !== null
                  textFormat: Text.PlainText
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.WordWrap
                  text: root.searchQuery.trim() !== ""
                    ? strings.t("empty.search_body")
                    : (root.scopeRestricted
                      ? strings.t("empty.filtered_body")
                      : strings.t("empty.body"))
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.searchQuery.trim() !== ""
                  text: strings.t("empty.clear_search")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  anchors.horizontalCenter: parent.horizontalCenter
                  onClicked: root.clearSearch()
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.searchQuery.trim() === ""
                    && (root.filterKey !== "all" || root.focusMode)
                  text: strings.t("empty.clear_filter")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  anchors.horizontalCenter: parent.horizontalCenter
                  onClicked: root.clearScope()
                }
              }
            }

            Text {
              visible: text !== ""
              textFormat: Text.PlainText
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: root.truncatedText()
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }
          }

          // ---- Detail view -------------------------------------------------
          Column {
            id: detailColumn
            visible: root.detailOpen
            width: parent.width
            spacing: Style.space(10)

            Item {
              width: parent.width
              height: backRow.implicitHeight

              Row {
                id: backRow
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.space(8)

                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  id: backButton
                  text: strings.t("pr.back")
                  iconText: root.mirrorArrows("←")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.closeDetail()
                }
                Text {
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  elide: Text.ElideRight
                  width: Math.max(0, parent.width - backButton.width - Style.space(8))
                  text: root.detail
                    ? root.detail.repo + "#" + Commons.I18n.formatNumber(root.detail.number)
                    : (root.selectedPr ? root.selectedPr.repo + "#" + Commons.I18n.formatNumber(root.selectedPr.number) : "")
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.detail
                ? root.detail.title
                : (root.selectedPr ? root.selectedPr.title : "")
              color: root.contentForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
            }

            Text {
              visible: root.detailLoading && !root.detail
              textFormat: Text.PlainText
              width: parent.width
              text: strings.t("detail.loading")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Text {
              visible: root.detailError !== "" && !root.detail
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.detailError !== "" ? strings.t("error." + root.detailError) : ""
              color: root.urgentColor
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Column {
              visible: root.detail !== null
              width: parent.width
              spacing: Style.space(6)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail ? root.prMeta(root.detail) : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail ? strings.t("pr.by").arg(root.detail.author) : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail
                  ? root.mirrorArrows(strings.t("pr.branches").arg(root.detail.headRef).arg(root.detail.baseRef))
                  : ""
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail
                  ? strings.t("pr.changed")
                    .arg(Commons.I18n.formatNumber(root.detail.changedFiles))
                    .arg(Commons.I18n.formatNumber(root.detail.additions))
                    .arg(Commons.I18n.formatNumber(root.detail.deletions))
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail
                  ? strings.tn("pr.comments", root.detail.comments).arg(Commons.I18n.formatNumber(root.detail.comments))
                    + " · " + strings.tn("pr.inline_comments", root.detail.inlineComments).arg(Commons.I18n.formatNumber(root.detail.inlineComments))
                    + (root.detail.inlinePartial ? " " + strings.t("detail.partial") : "")
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail
                  ? strings.t("detail.merge_state").arg(root.mergeStateText(root.detail.mergeStateStatus))
                    + (root.detail.headSha !== "" ? " · " + strings.t("pr.head_commit").arg(root.detail.headSha.slice(0, 7)) : "")
                    + (root.detail.autoMerge ? " · " + strings.t("detail.auto_merge") : "")
                    + (root.detail.queued
                      ? " · " + (root.detail.queuePosition > 0
                        ? strings.t("detail.queued").arg(Commons.I18n.formatNumber(root.detail.queuePosition))
                        : strings.t("detail.queued_generic"))
                      : "")
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.detail !== null && root.detail.labels.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail && root.detail.labels.length > 0
                  ? strings.t("detail.labels") + ": " + root.detail.labels.join(", ")
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.detail !== null && root.detail.assignees.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail && root.detail.assignees.length > 0
                  ? strings.t("detail.assignees") + ": " + root.detail.assignees.join(", ")
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.detail !== null && root.detail.local !== null
                  && root.detail.local.configured === true
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.localSummary()
                color: root.detail && root.detail.local && root.detail.local.dirty
                  ? root.urgentColor
                  : root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            // ---- Description ----------------------------------------------
            Column {
              visible: root.detail !== null
              width: parent.width
              spacing: Style.space(3)

              Text {
                textFormat: Text.PlainText
                text: strings.t("detail.description").toUpperCase()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail && root.detail.body !== "" ? root.detail.body : strings.t("detail.no_body")
                color: root.detail && root.detail.body !== "" ? root.contentForeground : root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            // ---- Checks ----------------------------------------------------
            Column {
              visible: root.detail !== null
              width: parent.width
              spacing: Style.space(4)

              Row {
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  text: strings.t("checks.title").toUpperCase()
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1
                }
                Text {
                  textFormat: Text.PlainText
                  text: root.detail ? root.checksSummaryLine(root.detail.checks) : ""
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }

              Text {
                visible: root.detail !== null && root.detail.checks.total === 0
                textFormat: Text.PlainText
                text: strings.t("checks.none")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Repeater {
                model: root.failedChecks.slice(0, 8)
                Row {
                  required property var modelData
                  spacing: Style.space(6)
                  Rectangle {
                    width: Style.space(6)
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.urgentColor
                  }
                  Text {
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    width: detailColumn.width - Style.space(90)
                    text: modelData.name
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: strings.t("checks.state.failed")
                    color: root.urgentColor
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }
                }
              }
              Text {
                visible: root.failedChecks.length > 8
                textFormat: Text.PlainText
                text: strings.t("checks.more").arg(Commons.I18n.formatNumber(Math.max(0, root.failedChecks.length - 8)))
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }

              Repeater {
                model: root.pendingChecks.slice(0, 5)
                Row {
                  required property var modelData
                  spacing: Style.space(6)
                  Rectangle {
                    width: Style.space(6)
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.contentForeground
                  }
                  Text {
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    width: detailColumn.width - Style.space(90)
                    text: modelData.name
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: strings.t("checks.state.pending")
                    color: root.dimForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }
                }
              }
              Text {
                visible: root.pendingChecks.length > 5
                textFormat: Text.PlainText
                text: strings.t("checks.more").arg(Commons.I18n.formatNumber(Math.max(0, root.pendingChecks.length - 5)))
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
            }

            // ---- Files -----------------------------------------------------
            Column {
              visible: root.detail !== null
              width: parent.width
              spacing: Style.space(4)

              Text {
                textFormat: Text.PlainText
                text: strings.t("detail.files").toUpperCase()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }
              Text {
                visible: root.detail !== null && root.detail.files.length === 0
                textFormat: Text.PlainText
                text: strings.t("detail.no_files")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Repeater {
                model: root.detail && root.detail.files ? root.detail.files.slice(0, 8) : []
                Rectangle {
                  required property var modelData
                  required property int index
                  width: detailColumn.width
                  height: filePath.implicitHeight + Style.space(6)
                  radius: Style.cornerRadius
                  color: index === root.inlineFileIndex && !root.isGitLab
                    ? Util.alpha(root.accentColor, 0.14)
                    : "transparent"

                  MouseArea {
                    anchors.fill: parent
                    enabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openFileDiff(index)
                  }

                  Text {
                    id: filePath
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(4)
                    anchors.right: fileStats.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideMiddle
                    text: modelData.path
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                  Text {
                    id: fileStats
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    text: strings.t("detail.file_stats")
                      .arg(Commons.I18n.formatNumber(modelData.additions))
                      .arg(Commons.I18n.formatNumber(modelData.deletions))
                    color: root.dimForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }
                }
              }
              Text {
                visible: root.detail !== null && root.detail.totalFiles > 8
                textFormat: Text.PlainText
                text: root.detail !== null && root.detail.totalFiles > 8
                  ? strings.t("detail.files_more").arg(Commons.I18n.formatNumber(Math.max(0, root.detail.totalFiles - 8)))
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
            }

            // ---- Reviews ---------------------------------------------------
            Column {
              visible: root.detail !== null
              width: parent.width
              spacing: Style.space(3)

              Text {
                textFormat: Text.PlainText
                text: strings.t("reviews.title").toUpperCase()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }
              Text {
                visible: root.reviewGroups.approved.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.reviewGroups.approved.length > 0 ? strings.t("reviews.approved").arg(root.reviewGroups.approved.join(", ")) : ""
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.reviewGroups.changes.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.reviewGroups.changes.length > 0 ? strings.t("reviews.changes").arg(root.reviewGroups.changes.join(", ")) : ""
                color: root.urgentColor
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.reviewGroups.requested.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.reviewGroups.requested.length > 0 ? strings.t("reviews.requested").arg(root.reviewGroups.requested.join(", ")) : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.reviewGroups.approved.length === 0
                  && root.reviewGroups.changes.length === 0
                  && root.reviewGroups.requested.length === 0
                  && root.reviewGroups.other.length === 0
                textFormat: Text.PlainText
                text: strings.t("reviews.none")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Repeater {
                model: root.detail && root.detail.reviewDetails ? root.detail.reviewDetails : []
                Text {
                  required property var modelData
                  textFormat: Text.PlainText
                  width: parent.width
                  elide: Text.ElideRight
                  text: (modelData.author !== "" ? modelData.author + " · " : "")
                    + strings.t("reviews.state." + String(modelData.state || "COMMENTED").toLowerCase())
                    + (modelData.body !== "" ? " · " + modelData.body : "")
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }
            }

            // ---- Review threads -------------------------------------------
            Column {
              visible: root.detail !== null && root.detail.threads.length > 0
              width: parent.width
              spacing: Style.space(4)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.detail && root.detail.threads.length > 0
                  ? strings.t("threads.title").toUpperCase()
                    + " · " + strings.t("threads.summary")
                      .arg(Commons.I18n.formatNumber(root.detail.openThreads))
                      .arg(Commons.I18n.formatNumber(Math.max(root.detail.inlineThreads, root.detail.threads.length)))
                    + (root.detail.threadsTruncated ? " " + strings.t("detail.partial") : "")
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }

              Repeater {
                model: root.detail && root.detail.threads ? root.detail.threads : []
                Rectangle {
                  required property int index
                  required property var modelData
                  width: detailColumn.width
                  height: threadInfo.implicitHeight + Style.space(10)
                  radius: Style.cornerRadius
                  color: index === root.threadCursor ? Util.alpha(root.accentColor, 0.14) : "transparent"
                  border.width: index === root.threadCursor ? 1 : 0
                  border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

                  Column {
                    id: threadInfo
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(2)

                    Text {
                      textFormat: Text.PlainText
                      width: parent.width
                      elide: Text.ElideRight
                      text: modelData.path + (modelData.line > 0 ? ":" + String(modelData.line) : "")
                      color: root.contentForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.bodySmall
                    }
                    Text {
                      textFormat: Text.PlainText
                      width: parent.width
                      wrapMode: Text.WordWrap
                      text: strings.t(modelData.isResolved ? "threads.resolved" : "threads.open")
                        + (modelData.isOutdated ? " · " + strings.t("threads.outdated") : "")
                        + (modelData.comments.length > 0 && modelData.comments[0].author !== ""
                          ? " · " + modelData.comments[0].author : "")
                        + (modelData.commentsTotal > 1
                          ? " · " + strings.tn("threads.comments", modelData.commentsTotal).arg(Commons.I18n.formatNumber(modelData.commentsTotal))
                          : "")
                      color: modelData.isResolved ? root.dimForeground : root.urgentColor
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.caption
                    }
                    Text {
                      visible: modelData.comments.length > 0 && modelData.comments[0].body !== ""
                      textFormat: Text.PlainText
                      width: parent.width
                      wrapMode: Text.WordWrap
                      maximumLineCount: 3
                      elide: Text.ElideRight
                      text: modelData.comments.length > 0 ? modelData.comments[0].body : ""
                      color: root.contentForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.bodySmall
                    }
                  }
                  MouseArea {
                    anchors.fill: parent
                    onClicked: root.threadCursor = index
                  }
                }
              }

              Flow {
                objectName: "prThreadSectionActions"
                width: parent.width
                spacing: Style.space(6)

                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: root.selectedThread && root.selectedThread.isResolved
                    ? strings.t("threads.unresolve")
                    : strings.t("threads.resolve")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning && root.selectedThread !== null
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startThreadResolve()
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("threads.reply")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning && root.selectedThread !== null
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("reply-thread")
                }
                Button {
                  objectName: "prThreadViewButton"
                  Accessible.role: Accessible.Button
                  Accessible.name: tooltipText
                  iconText: "󰈈"
                  iconSize: Style.font.bodySmall
                  tooltipText: strings.t("threads.view_full")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning && root.selectedThread !== null
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.openThreadDetail(root.selectedThread)
                }
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: strings.t("threads.hint")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
            }

            // ---- Review composer ------------------------------------------
            Rectangle {
              visible: root.composeMode !== ""
              width: parent.width
              height: composeColumn.implicitHeight + Style.space(20)
              radius: Style.cornerRadius
              color: Util.alpha(root.accentColor, 0.12)
              border.width: 1
              border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

              Column {
                id: composeColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(12)
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.composeTitle()
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }

                Flow {
                  visible: root.composeMode === "manage"
                  width: parent.width
                  spacing: Style.space(6)

                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("compose.kind_label")
                    selected: root.manageKind === "label"
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.setManageKind("label")
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("compose.kind_assignee")
                    selected: root.manageKind === "assignee"
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.setManageKind("assignee")
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("compose.kind_reviewer")
                    selected: root.manageKind === "reviewer"
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.setManageKind("reviewer")
                  }
                }

                Flow {
                  visible: root.composeMode === "manage" && root.manageItems.length > 0
                  width: parent.width
                  spacing: Style.space(6)

                  Repeater {
                    model: root.composeMode === "manage" ? root.manageItems : []
                    Button {
                      Accessible.role: Accessible.Button
                      Accessible.name: text !== "" ? text : tooltipText
                      required property var modelData
                      text: modelData.label + " ×"
                      fontSize: Style.font.bodySmall
                      bordered: true
                      foreground: root.contentForeground
                      fontFamily: root.contentFontFamily
                      enabled: !root.actionRunning
                      opacity: enabled ? 1 : 0.45
                      onClicked: root.startRemoveMeta(modelData.value)
                    }
                  }
                }

                Text {
                  visible: root.composeMode === "manage" && root.manageItems.length === 0
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.composeMode === "manage" && root.manageItems.length === 0
                    ? strings.t("compose.empty_" + root.manageKind)
                    : ""
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                }

                TextField {
                  id: composeLineField
                  visible: root.composeMode === "inline-comment"
                  width: Style.space(160)
                  placeholderText: strings.t("compose.inline_line")
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  text: String(root.composeInlineLine)
                  onTextChanged: {
                    var parsed = parseInt(text, 10)
                    if (isFinite(parsed) && parsed >= 1 && parsed <= 100000 && parsed !== root.composeInlineLine) {
                      root.composeInlineLine = parsed
                    }
                  }
                  Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                      root.cancelCompose()
                      event.accepted = true
                    }
                  }
                }

                TextField {
                  id: composeField
                  visible: !root.composeMultiline()
                  width: parent.width
                  placeholderText: root.composePlaceholder()
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  maximumLength: root.composeMaxLength()
                  onTextChanged: {
                    if (root.composeText !== text) root.composeText = text
                  }
                  Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                      root.cancelCompose()
                      event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                      root.submitCompose()
                      event.accepted = true
                    }
                  }
                }

                Controls.TextArea {
                  id: composeArea
                  visible: root.composeMultiline()
                  width: parent.width
                  height: Style.space(root.composeMode === "reply-thread" ? 64 : 84)
                  placeholderText: root.composePlaceholder()
                  placeholderTextColor: Util.alpha(root.contentForeground, 0.5)
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.body
                  wrapMode: TextEdit.Wrap
                  background: Rectangle {
                    color: Util.alpha(root.contentForeground, 0.04)
                    border.width: 1
                    border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)
                    radius: Style.cornerRadius
                  }
                  onTextChanged: {
                    if (root.composeText !== text) root.composeText = text
                  }
                  Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                      root.cancelCompose()
                      event.accepted = true
                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        && (event.modifiers & Qt.ControlModifier)) {
                      root.submitCompose()
                      event.accepted = true
                    }
                  }
                }

                Flow {
                  width: parent.width
                  spacing: Style.space(6)

                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: root.composeMode === "manage" ? strings.t("compose.add") : strings.t("compose.submit")
                    selected: true
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning
                      && (!(root.composeMode === "comment" || root.composeMode === "edit-title"
                          || root.composeMode === "reply-thread" || root.composeMode === "manage"
                          || root.composeMode === "inline-comment")
                        || root.composeText.trim() !== "")
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.submitCompose()
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("compose.cancel")
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.cancelCompose()
                  }
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.composeMultiline()
                    ? strings.t("compose.hint_multiline")
                    : (root.composeMode === "manage" && root.manageItems.length > 0
                      ? strings.t("compose.remove_hint") + " · " + strings.t("compose.hint")
                      : strings.t("compose.hint"))
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }
            }

            // ---- Confirm strip --------------------------------------------
            Rectangle {
              visible: root.confirmMode !== ""
              width: parent.width
              height: confirmColumn.implicitHeight + Style.space(20)
              radius: Style.cornerRadius
              color: Util.alpha(root.accentColor, 0.12)
              border.width: 1
              border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

              Column {
                id: confirmColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(12)
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.confirmText()
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }

                Flow {
                  width: parent.width
                  spacing: Style.space(6)

                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    visible: root.confirmMode === "merge" && root.mergeMethods.length > 1
                    text: strings.t("pr.method").arg(strings.t("merge." + root.mergeMethod()))
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.cycleMethod(1)
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    visible: root.confirmMode === "merge"
                    text: strings.t("pr.auto_merge")
                    iconText: root.autoMerge ? "󰄬" : ""
                    selected: root.autoMerge
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.autoMerge = !root.autoMerge
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    visible: root.confirmMode === "close" || root.confirmMode === "merge"
                    text: strings.t("pr.delete_branch")
                    iconText: root.deleteBranch ? "󰄬" : ""
                    selected: root.deleteBranch
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.deleteBranch = !root.deleteBranch
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("confirm.button")
                    selected: true
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.executeConfirm()
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("confirm.cancel")
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.cancelConfirm()
                  }
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.confirmHint()
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }
            }

            // ---- Action buttons -------------------------------------------
            Column {
              visible: root.detail !== null
              width: parent.width
              spacing: Style.space(6)

              JustifiedButtonFlow {
                objectName: "prDetailActions"
                width: parent.width
                spacing: Style.space(6)

                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("pr.open")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.actionOpen()
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("pr.copy")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.actionCopy()
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("pr.copy_ref")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.actionCopyRef()
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("pr.ask_agent")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.actionAskAgent()
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.local !== null
                    && root.detail.local.checkout !== ""
                  text: strings.t("pr.open_local")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startLocalConfirm("local-open")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.local !== null
                    && root.detail.local.checkout !== ""
                  text: strings.t("pr.checkout")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startLocalConfirm("local-checkout")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.local !== null
                    && root.detail.local.checkout !== ""
                  text: strings.t("pr.worktree")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startLocalConfirm("local-worktree")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.canApprove && root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.approve")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startConfirm("approve")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.canApprove && root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.comment")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("comment")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.canApprove && root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.request_changes")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("request-changes")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.isGitLab && root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.unapprove")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startConfirm("unapprove")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.merge")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: root.mergeReason === "" && !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  tooltipText: root.mergeReason !== "" ? strings.t("merge_blocked." + root.mergeReason) : ""
                  onClicked: root.startConfirm("merge")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.close")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startConfirm("close")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.state === "CLOSED"
                  text: strings.t("pr.reopen")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.runAction("reopen", [
                    "reopen", "--repo", root.detail.repo, "--number", String(root.detail.number)
                  ])
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.detail.state !== "CLOSED"
                  text: root.detail && root.detail.isDraft
                    ? strings.t("pr.mark_ready")
                    : strings.t("pr.convert_draft")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: {
                    if (!root.detail) return
                    if (root.detail.isDraft) {
                      root.runAction("ready", [
                        "ready", "--repo", root.detail.repo, "--number", String(root.detail.number)
                      ])
                    } else {
                      root.runAction("draft", [
                        "ready", "--repo", root.detail.repo, "--number", String(root.detail.number), "--undo"
                      ])
                    }
                  }
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null
                  text: strings.t("pr.edit_title")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("edit-title")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null
                  text: strings.t("pr.edit_body")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("edit-body")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null
                  text: strings.t("pr.edit_meta")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("manage")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.detail !== null && root.selectedInlineFile !== null
                  text: strings.t("pr.view_diff")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.openFileDiff(root.inlineFileIndex)
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.dismissibleReview() !== null
                  text: strings.t("pr.dismiss_review")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("dismiss-review")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  visible: root.canApprove && root.detail !== null && root.detail.state !== "CLOSED"
                  text: strings.t("pr.approve_comment")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startCompose("approve-comment")
                }
              }

              Text {
                visible: root.mergeReason !== "" && root.confirmMode === ""
                  && root.detail !== null && root.detail.state !== "CLOSED"
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.mergeReason !== "" ? strings.t("merge_blocked." + root.mergeReason) : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
              Text {
                visible: root.actionRunning
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.actionRunningText()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }
          }

          // ---- Issue detail ------------------------------------------------
          Column {
            id: issueColumn
            visible: root.issueOpen
            width: parent.width
            spacing: Style.space(10)

            Item {
              width: parent.width
              height: issueBackRow.implicitHeight

              Row {
                id: issueBackRow
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.space(8)

                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  id: issueBackButton
                  text: strings.t("pr.back")
                  iconText: root.mirrorArrows("←")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.closeIssue()
                }
                Text {
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  elide: Text.ElideRight
                  width: Math.max(0, parent.width - issueBackButton.width - Style.space(8))
                  text: root.issueDetail
                    ? root.issueDetail.repo + "#" + Commons.I18n.formatNumber(root.issueDetail.number)
                    : root.issueKey
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.issueDetail ? root.issueDetail.title : ""
              color: root.contentForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
            }

            Text {
              visible: root.issueLoading && !root.issueDetail
              textFormat: Text.PlainText
              width: parent.width
              text: strings.t("issue.loading")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Text {
              visible: root.issueError !== "" && !root.issueDetail
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.issueError !== "" ? strings.t("error." + root.issueError) : ""
              color: root.urgentColor
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Column {
              visible: root.issueDetail !== null
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.issueDetail
                  ? root.issueDetail.state
                    + (root.issueDetail.stateReason !== "" ? " (" + root.issueDetail.stateReason + ")" : "")
                    + " · " + strings.t("pr.by").arg(root.issueDetail.author)
                    + " · " + strings.t("pr.updated").arg(root.ageText(root.issueDetail.updatedAt))
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.issueDetail && root.issueDetail.body !== ""
                  ? root.issueDetail.body
                  : strings.t("detail.no_body")
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                visible: root.issueDetail !== null && root.issueDetail.labels.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.issueDetail && root.issueDetail.labels.length > 0
                  ? strings.t("detail.labels") + ": " + root.issueDetail.labels.join(", ")
                  : ""
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Flow {
                visible: root.issueDetail !== null && root.issueDetail.labels.length > 0
                width: parent.width
                spacing: Style.space(6)
                Repeater {
                  model: root.issueDetail ? root.issueDetail.labels : []
                  Button {
                    required property var modelData
                    Accessible.role: Accessible.Button
                    Accessible.name: strings.t("issue.remove_label").arg(modelData)
                    text: modelData + " ×"
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.startIssueConfirm("issue-remove-label", modelData)
                  }
                }
              }

              Text {
                visible: root.issueDetail !== null && root.issueDetail.assignees.length > 0
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.issueDetail && root.issueDetail.assignees.length > 0
                  ? strings.t("detail.assignees") + ": " + root.issueDetail.assignees.join(", ")
                  : ""
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Flow {
                visible: root.issueDetail !== null && root.issueDetail.assignees.length > 0
                width: parent.width
                spacing: Style.space(6)
                Repeater {
                  model: root.issueDetail ? root.issueDetail.assignees : []
                  Button {
                    required property var modelData
                    Accessible.role: Accessible.Button
                    Accessible.name: strings.t("issue.remove_assignee").arg(modelData)
                    text: modelData + " ×"
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.startIssueConfirm("issue-remove-assignee", modelData)
                  }
                }
              }

              Text {
                textFormat: Text.PlainText
                text: strings.t("issue.comments").toUpperCase()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }
              Text {
                visible: root.issueDetail !== null && root.issueDetail.comments.length === 0
                textFormat: Text.PlainText
                width: parent.width
                text: strings.t("issue.no_comments")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Repeater {
                model: root.issueDetail ? root.issueDetail.comments : []
                Column {
                  required property var modelData
                  width: issueColumn.width
                  spacing: Style.space(2)
                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    elide: Text.ElideRight
                    text: (modelData.author !== "" ? modelData.author + " · " : "")
                      + strings.t("pr.updated").arg(root.ageText(modelData.createdAt))
                    color: root.dimForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    text: modelData.body
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }

              Text {
                visible: root.issueDetail !== null && root.issueDetail.timeline.length > 0
                textFormat: Text.PlainText
                text: strings.t("issue.timeline").toUpperCase()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }
              Repeater {
                model: root.issueDetail ? root.issueDetail.timeline : []
                Text {
                  required property var modelData
                  textFormat: Text.PlainText
                  width: parent.width
                  elide: Text.ElideRight
                  text: (modelData.author !== "" ? modelData.author + " · " : "")
                    + strings.t("issue.event." + modelData.kind)
                    + (modelData.body !== "" ? " · " + modelData.body : "")
                    + (modelData.createdAt !== "" ? " · " + root.ageText(modelData.createdAt) : "")
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }

              JustifiedButtonFlow {
                objectName: "prIssueActions"
                width: parent.width
                spacing: Style.space(6)
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("pr.comment")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startIssueCompose("issue-comment")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: root.issueDetail && root.issueDetail.state === "CLOSED"
                    ? strings.t("pr.reopen") : strings.t("pr.close")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startIssueConfirm(root.issueDetail && root.issueDetail.state === "CLOSED"
                    ? "issue-reopen" : "issue-close")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("issue.add_label")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startIssueCompose("issue-add-label")
                }
                Button {
                  Accessible.role: Accessible.Button
                  Accessible.name: text !== "" ? text : tooltipText
                  text: strings.t("issue.add_assignee")
                  fontSize: Style.font.bodySmall
                  bordered: true
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  enabled: !root.actionRunning
                  opacity: enabled ? 1 : 0.45
                  onClicked: root.startIssueCompose("issue-add-assignee")
                }
              }

              Rectangle {
                visible: root.issueComposeMode !== ""
                width: parent.width
                height: issueComposeColumn.implicitHeight + Style.space(20)
                radius: Style.cornerRadius
                color: Util.alpha(root.accentColor, 0.12)
                border.width: 1
                border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

                Column {
                  id: issueComposeColumn
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: Style.space(12)
                  anchors.rightMargin: Style.space(12)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(8)

                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: root.issueComposeMode === "issue-comment"
                      ? strings.t("issue.compose_comment")
                      : (root.issueComposeMode === "issue-add-label"
                        ? strings.t("issue.add_label") : strings.t("issue.add_assignee"))
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }
                  TextField {
                    id: issueComposeField
                    width: parent.width
                    placeholderText: root.issueComposeMode === "issue-comment"
                      ? strings.t("compose.comment_placeholder")
                      : (root.issueComposeMode === "issue-add-label"
                        ? strings.t("compose.add_label_placeholder")
                        : strings.t("compose.add_assignee_placeholder"))
                    foreground: root.contentForeground
                    font.family: root.contentFontFamily
                    onTextChanged: {
                      if (root.issueComposeText !== text) root.issueComposeText = text
                    }
                    Keys.onPressed: function(event) {
                      if (event.key === Qt.Key_Escape) {
                        root.issueComposeMode = ""
                        root.issueComposeText = ""
                        event.accepted = true
                      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.submitIssueCompose()
                        event.accepted = true
                      }
                    }
                  }
                  Flow {
                    visible: root.issueComposeMode === "issue-add-label"
                      && root.issueDetail !== null && root.issueDetail.availableLabels.length > 0
                    width: parent.width
                    spacing: Style.space(6)
                    Repeater {
                      model: root.issueDetail ? root.issueDetail.availableLabels : []
                      Button {
                        required property var modelData
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData
                        text: modelData
                        fontSize: Style.font.bodySmall
                        bordered: true
                        foreground: root.contentForeground
                        fontFamily: root.contentFontFamily
                        onClicked: {
                          var content = panel.loadedContent
                          if (content && content.setIssueComposeText) content.setIssueComposeText(modelData)
                        }
                      }
                    }
                  }
                  Flow {
                    visible: root.issueComposeMode === "issue-add-assignee"
                      && root.issueDetail !== null && root.issueDetail.availableAssignees.length > 0
                    width: parent.width
                    spacing: Style.space(6)
                    Repeater {
                      model: root.issueDetail ? root.issueDetail.availableAssignees : []
                      Button {
                        required property var modelData
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData
                        text: modelData
                        fontSize: Style.font.bodySmall
                        bordered: true
                        foreground: root.contentForeground
                        fontFamily: root.contentFontFamily
                        onClicked: {
                          var content = panel.loadedContent
                          if (content && content.setIssueComposeText) content.setIssueComposeText(modelData)
                        }
                      }
                    }
                  }
                  Row {
                    spacing: Style.space(6)
                    Button {
                      Accessible.role: Accessible.Button
                      Accessible.name: text !== "" ? text : tooltipText
                      text: strings.t("compose.submit")
                      selected: true
                      fontSize: Style.font.bodySmall
                      bordered: true
                      foreground: root.contentForeground
                      fontFamily: root.contentFontFamily
                      enabled: !root.actionRunning
                      opacity: enabled ? 1 : 0.45
                      onClicked: root.submitIssueCompose()
                    }
                    Button {
                      Accessible.role: Accessible.Button
                      Accessible.name: text !== "" ? text : tooltipText
                      text: strings.t("compose.cancel")
                      fontSize: Style.font.bodySmall
                      bordered: true
                      foreground: root.contentForeground
                      fontFamily: root.contentFontFamily
                      onClicked: {
                        root.issueComposeMode = ""
                        root.issueComposeText = ""
                      }
                    }
                  }
                }
              }

              Rectangle {
                visible: root.confirmMode !== ""
                width: parent.width
                height: issueConfirmColumn.implicitHeight + Style.space(20)
                radius: Style.cornerRadius
                color: Util.alpha(root.accentColor, 0.12)
                border.width: 1
                border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

                Column {
                  id: issueConfirmColumn
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: Style.space(12)
                  anchors.rightMargin: Style.space(12)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(8)
                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: root.confirmText()
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }
                  Row {
                    spacing: Style.space(6)
                    Button {
                      Accessible.role: Accessible.Button
                      Accessible.name: text !== "" ? text : tooltipText
                      text: strings.t("confirm.button")
                      selected: true
                      fontSize: Style.font.bodySmall
                      bordered: true
                      foreground: root.contentForeground
                      fontFamily: root.contentFontFamily
                      enabled: !root.actionRunning
                      opacity: enabled ? 1 : 0.45
                      onClicked: root.executeConfirm()
                    }
                    Button {
                      Accessible.role: Accessible.Button
                      Accessible.name: text !== "" ? text : tooltipText
                      text: strings.t("confirm.cancel")
                      fontSize: Style.font.bodySmall
                      bordered: true
                      foreground: root.contentForeground
                      fontFamily: root.contentFontFamily
                      onClicked: root.cancelConfirm()
                    }
                  }
                }
              }

              Text {
                visible: root.actionRunning
                textFormat: Text.PlainText
                width: parent.width
                text: root.actionRunningText()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }
          }

          // ---- Footer -----------------------------------------------------
          Text {
            visible: root.footerMetaText !== ""
            textFormat: Text.PlainText
            width: parent.width
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: root.footerMetaText
            color: root.dimForeground
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: root.searchEditing
              ? strings.t("search.keys")
              : (root.detailOpen ? strings.t("footer.keys_detail") : strings.t("footer.keys_list"))
            color: root.dimForeground
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      // ---- Fixed toast overlay ----------------------------------------
      Rectangle {
        id: toastOverlay
        objectName: "prToastOverlay"
        visible: root.toast !== ""
        z: 70
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Style.space(10)
        anchors.rightMargin: Style.space(10)
        anchors.topMargin: Style.space(8)
        height: toastText.implicitHeight + Style.space(12)
        radius: Style.cornerRadius
        color: Commons.Color.popups.background
        border.width: 1
        border.color: Util.alpha(root.toastError ? root.urgentColor : root.accentColor, 0.7)

        Text {
          id: toastText
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          text: root.toast
          wrapMode: Text.WordWrap
          color: root.toastError ? root.urgentColor : root.contentForeground
          font.family: root.contentFontFamily
          font.pixelSize: Style.font.bodySmall
        }
        MouseArea {
          anchors.fill: parent
          enabled: root.undoAvailable && !root.toastError && !root.actionRunning
          hoverEnabled: true
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: root.undoLastRead()
        }
      }

      // ---- In-panel menus: filter and settings -------------------------
      // Both menus live above the scrollable content, with a single backdrop
      // that closes them when clicking anywhere else inside the panel.
      Item {
        id: menuOverlay
        anchors.fill: parent
        z: 50
        visible: root.filterOpen || root.settingsOpen || root.insightsOpen

        MouseArea {
          id: menuBackdrop
          objectName: "prMenuBackdrop"
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          hoverEnabled: true
          onClicked: {
            root.filterOpen = false
            root.settingsOpen = false
            root.insightsOpen = false
          }
        }

        // ---- Owner filter menu -----------------------------------------
        Rectangle {
          id: filterCard
          objectName: "prFilterCard"
          visible: root.filterOpen
          readonly property point anchorPos: filterButton.mapToItem(keyCatcher, 0, 0)
          width: Math.min(keyCatcher.width, Style.space(340))
          x: Math.max(0, Math.min(keyCatcher.width - width,
            anchorPos.x + filterButton.width - width))
          y: Math.max(0, Math.min(keyCatcher.height - Style.space(120),
            anchorPos.y + filterButton.height + Style.space(6)))
          height: Math.max(Style.space(90), Math.min(
            filterColumn.implicitHeight + Style.space(16),
            keyCatcher.height - y - Style.space(8)))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.width: 1
          border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) { mouse.accepted = true }
          }

          Flickable {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            contentWidth: width
            contentHeight: filterColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
              id: filterColumn
              width: parent.width
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: strings.t("filter.keys")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }

              Repeater {
                model: root.filterOptions
                Rectangle {
                  required property var modelData
                  required property int index
                  width: filterColumn.width
                  height: Math.max(44, Style.space(44))
                  radius: Style.cornerRadius
                  color: index === root.filterCursor
                    ? Style.selectedFillFor(root.contentForeground, root.accentColor)
                    : (filterMouse.containsMouse ? Style.hoverFillFor(root.contentForeground, root.accentColor) : "transparent")
                  Accessible.role: Accessible.Button
                  Accessible.name: modelData.labelKey ? strings.t(modelData.labelKey) : modelData.label

                  MouseArea {
                    id: filterMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.filterCursor = index
                    onClicked: root.applyFilter(index)
                  }

                  Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(28)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: modelData.labelKey ? strings.t(modelData.labelKey) : modelData.label
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: modelData.key === root.filterKey
                  }

                  Text {
                    visible: modelData.key === root.filterKey
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰄬"
                    color: root.accentColor
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }

              Rectangle {
                width: filterColumn.width
                height: 1
                color: Util.alpha(root.contentForeground, 0.12)
              }

              Rectangle {
                width: filterColumn.width
                height: Math.max(44, Style.space(44))
                radius: Style.cornerRadius
                color: focusToggleMouse.containsMouse
                  ? Style.hoverFillFor(root.contentForeground, root.accentColor)
                  : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: strings.t("focus.mode").arg(root.focusMode ? strings.t("focus.on") : strings.t("focus.off"))

                MouseArea {
                  id: focusToggleMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.toggleFocusMode()
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(28)
                  anchors.verticalCenter: parent.verticalCenter
                  elide: Text.ElideRight
                  text: strings.t("focus.mode").arg(root.focusMode ? strings.t("focus.on") : strings.t("focus.off"))
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: root.focusMode
                }

                Text {
                  visible: root.focusMode
                  textFormat: Text.PlainText
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  text: "󰄬"
                  color: root.accentColor
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              Rectangle {
                width: filterColumn.width
                height: Math.max(44, Style.space(44))
                radius: Style.cornerRadius
                color: reasonFilterMouse.containsMouse
                  ? Style.hoverFillFor(root.contentForeground, root.accentColor)
                  : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: strings.t("filter.reason").arg(root.inboxReasonFilter === "" ? strings.t("filter.all") : root.inboxReasonFilter)
                MouseArea {
                  id: reasonFilterMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.cycleInboxReason()
                }
                Text {
                  textFormat: Text.PlainText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  elide: Text.ElideRight
                  text: strings.t("filter.reason").arg(root.inboxReasonFilter === "" ? strings.t("filter.all") : root.inboxReasonFilter)
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: root.inboxReasonFilter !== ""
                }
              }
              Rectangle {
                width: filterColumn.width
                height: Math.max(44, Style.space(44))
                radius: Style.cornerRadius
                color: typeFilterMouse.containsMouse
                  ? Style.hoverFillFor(root.contentForeground, root.accentColor)
                  : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: strings.t("filter.type").arg(root.inboxTypeFilter === "" ? strings.t("filter.all") : root.inboxTypeFilter)
                MouseArea {
                  id: typeFilterMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.cycleInboxType()
                }
                Text {
                  textFormat: Text.PlainText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  elide: Text.ElideRight
                  text: strings.t("filter.type").arg(root.inboxTypeFilter === "" ? strings.t("filter.all") : root.inboxTypeFilter)
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: root.inboxTypeFilter !== ""
                }
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                topPadding: Style.space(4)
                text: strings.t("focus.owners").toUpperCase()
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1
              }

              Repeater {
                model: root.focusMenuOptions
                Rectangle {
                  required property var modelData
                  required property int index
                  width: filterColumn.width
                  height: Math.max(44, Style.space(44))
                  radius: Style.cornerRadius
                  color: focusRowMouse.containsMouse
                    ? Style.hoverFillFor(root.contentForeground, root.accentColor)
                    : "transparent"
                  Accessible.role: Accessible.Button
                  Accessible.name: modelData.labelKey ? strings.t(modelData.labelKey) : modelData.label

                  MouseArea {
                    id: focusRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleFocusOwner(modelData.key)
                  }

                  Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(28)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: modelData.labelKey ? strings.t(modelData.labelKey) : modelData.label
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }

                  Text {
                    visible: root.focusOwnerSelected(modelData.key)
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰄬"
                    color: root.accentColor
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }
            }
          }
        }

        // ---- In-panel settings -----------------------------------------
        Rectangle {
          id: settingsCard
          objectName: "prSettingsCard"
          visible: root.settingsOpen
          readonly property point anchorPos: settingsButton.mapToItem(keyCatcher, 0, 0)
          width: Math.min(keyCatcher.width, Style.space(360))
          x: Math.max(0, Math.min(keyCatcher.width - width,
            anchorPos.x + settingsButton.width - width))
          y: Math.max(0, Math.min(keyCatcher.height - Style.space(120),
            anchorPos.y + settingsButton.height + Style.space(6)))
          height: Math.max(Style.space(90), Math.min(
            settingsColumn.implicitHeight + Style.space(16),
            keyCatcher.height - y - Style.space(8)))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.width: 1
          border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) { mouse.accepted = true }
          }

          Flickable {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            contentWidth: width
            contentHeight: settingsColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
              id: settingsColumn
              width: parent.width
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: strings.t("settings.title")
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              Text {
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: strings.t("settings.hint")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }

              Repeater {
                model: root.settingsItems()
                Rectangle {
                  required property var modelData
                  required property int index
                  width: settingsColumn.width
                  height: Math.max(44, Style.space(44))
                  radius: Style.cornerRadius
                  opacity: root.settingsEnabled(modelData) ? 1 : 0.45
                  color: index === root.settingsCursor
                    ? Style.selectedFillFor(root.contentForeground, root.accentColor)
                    : (settingsMouse.containsMouse ? Style.hoverFillFor(root.contentForeground, root.accentColor) : "transparent")
                  Accessible.role: Accessible.Button
                  Accessible.name: root.settingsLabel(modelData)

                  MouseArea {
                    id: settingsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.settingsEnabled(modelData) ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onEntered: root.settingsCursor = index
                    onClicked: root.activateSettings(index)
                  }

                  Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: root.settingsLabel(modelData)
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.bold: index === root.settingsCursor
                  }
                }
              }
            }
          }
        }

        // ---- Repositories and contributions -----------------------------
        Rectangle {
          id: insightsCard
          objectName: "prInsightsCard"
          visible: root.insightsOpen
          width: Math.min(keyCatcher.width, Style.space(420))
          x: Math.max(0, Math.round((keyCatcher.width - width) / 2))
          y: Math.max(Style.space(8), Math.min(keyCatcher.height - Style.space(120),
            Style.space(56)))
          height: Math.max(Style.space(90), Math.min(
            insightsColumn.implicitHeight + Style.space(16),
            keyCatcher.height - y - Style.space(8)))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.width: 1
          border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) { mouse.accepted = true }
          }

          Flickable {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            contentWidth: width
            contentHeight: insightsColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
              id: insightsColumn
              width: parent.width
              spacing: Style.space(4)

              Text {
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: strings.t("insights.title")
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: strings.t("insights.hint")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
              Text {
                visible: root.extrasLoading && !root.extras
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: strings.t("insights.loading")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.extras !== null && root.extras.contributions
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: root.extras && root.extras.contributions
                  ? strings.t("insights.contributions").arg(Commons.I18n.formatNumber(root.extras.contributions.total))
                  : ""
                color: root.accentColor
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
              Row {
                visible: root.contributionDays.length > 0
                spacing: Style.space(2)
                Repeater {
                  model: root.contributionDays
                  Rectangle {
                    required property var modelData
                    width: Style.space(12)
                    height: width
                    radius: 2
                    border.width: root.selectedContributionDay !== null && root.selectedContributionDay.date === modelData.date ? 1 : 0
                    border.color: root.contentForeground
                    color: modelData.count > 0
                      ? Util.alpha(root.accentColor, Math.min(1, 0.25 + modelData.count * 0.15))
                      : Util.alpha(root.contentForeground, 0.08)
                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.insightsSelectedDay = modelData.date
                    }
                  }
                }
              }
              Text {
                visible: root.selectedContributionDay !== null
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: root.selectedContributionDay
                  ? strings.t("insights.day_count").arg(root.selectedContributionDay.date).arg(Commons.I18n.formatNumber(root.selectedContributionDay.count))
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
              Text {
                visible: root.extras !== null && root.extras.generatedAt
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: root.extras && root.extras.generatedAt
                  ? strings.t("insights.updated").arg(root.ageText(root.extras.generatedAt))
                    + (root.extras.cacheHit ? " · " + strings.t("insights.cached") : "")
                  : ""
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
              TextField {
                visible: root.extras !== null && root.extras.repos.length > 0
                width: parent.width
                placeholderText: strings.t("insights.filter_placeholder")
                foreground: root.contentForeground
                font.family: root.contentFontFamily
                onTextChanged: {
                  if (root.insightsRepoQuery !== text) root.insightsRepoQuery = text
                }
              }
              Text {
                visible: root.extras && root.extras.warning !== ""
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.extras && root.extras.warning
                  ? strings.t("insights.warning").arg(strings.t("error." + root.extras.warning))
                  : ""
                color: root.urgentColor
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
              Text {
                visible: root.extras !== null && root.filteredExtraRepos.length === 0
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                text: root.extras && root.extras.repos.length > 0 && root.insightsRepoQuery.trim() !== ""
                  ? strings.t("insights.no_match") : strings.t("insights.empty")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Repeater {
                model: root.filteredExtraRepos
                Rectangle {
                  required property var modelData
                  width: insightsColumn.width
                  height: repoColumn.implicitHeight + Style.space(12)
                  radius: Style.cornerRadius
                  color: Util.alpha(root.contentForeground, 0.04)

                  Column {
                    id: repoColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(2)

                    Text {
                      textFormat: Text.PlainText
                      width: parent.width
                      elide: Text.ElideRight
                      text: modelData.repo
                      color: root.contentForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                    }
                    Text {
                      textFormat: Text.PlainText
                      width: parent.width
                      elide: Text.ElideRight
                      text: modelData.release && modelData.release.tag
                        ? strings.t("insights.release").arg(modelData.release.tag + (modelData.release.name ? " · " + modelData.release.name : ""))
                        : ""
                      color: modelData.release && modelData.release.url ? root.contentForeground : root.dimForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.caption
                      MouseArea {
                        anchors.fill: parent
                        enabled: modelData.release && modelData.release.url !== ""
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (modelData.release) root.openUrl(modelData.release.url)
                      }
                    }
                    Text {
                      textFormat: Text.PlainText
                      width: parent.width
                      elide: Text.ElideRight
                      text: modelData.commit && modelData.commit.sha
                        ? strings.t("insights.commit").arg(modelData.commit.sha.slice(0, 7) + (modelData.commit.message ? " · " + modelData.commit.message : ""))
                        : ""
                      color: modelData.commit && modelData.commit.url ? root.contentForeground : root.dimForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.caption
                      MouseArea {
                        anchors.fill: parent
                        enabled: modelData.commit && modelData.commit.url !== ""
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (modelData.commit) root.openUrl(modelData.commit.url)
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }

      // ---- Full review thread overlay -----------------------------------
      Item {
        id: threadOverlay
        objectName: "prThreadOverlay"
        anchors.fill: parent
        z: 61
        visible: root.threadDetailOpen

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onClicked: root.closeThreadDetail()
        }

        Rectangle {
          id: threadCard
          objectName: "prThreadCard"
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(parent.width - Style.space(16), Style.space(620))
          height: Math.min(parent.height - Style.space(16), Style.space(620))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.width: 1
          border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) { mouse.accepted = true }
          }

          Column {
            id: threadColumn
            anchors.fill: parent
            anchors.margins: Style.space(10)
            spacing: Style.space(6)

            Row {
              id: threadHeader
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                width: Math.max(0, parent.width - threadCloseButton.width - Style.space(8))
                elide: Text.ElideMiddle
                text: root.threadDetailTitle()
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Button {
                id: threadCloseButton
                objectName: "prThreadCloseButton"
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("file.close")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                onClicked: root.closeThreadDetail()
              }
            }

            Text {
              id: threadStatus
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: (root.threadDetailIsResolved() ? strings.t("threads.resolved") : strings.t("threads.open"))
                + (root.threadDetail && root.threadDetail.isOutdated ? " · " + strings.t("threads.outdated") : "")
                + " · " + strings.tn("threads.comments", root.threadDetailCommentsTotal())
                  .arg(Commons.I18n.formatNumber(root.threadDetailCommentsTotal()))
              color: root.threadDetailIsResolved() ? root.dimForeground : root.urgentColor
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }

            Text {
              id: threadHint
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: strings.t("threads.detail_hint")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }

            Text {
              visible: root.threadDetailLoading && root.threadDetail === null
              textFormat: Text.PlainText
              text: strings.t("threads.detail_loading")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              visible: root.threadDetailError !== "" && root.threadDetail === null
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.threadDetailError !== "" ? strings.t("error." + root.threadDetailError) : ""
              color: root.urgentColor
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Flickable {
              id: threadFlick
              objectName: "prThreadFlick"
              width: parent.width
              height: Math.max(Style.space(120),
                threadCard.height - threadHeader.implicitHeight - threadStatus.implicitHeight
                - threadHint.implicitHeight - Style.space(84))
              contentWidth: threadContent.implicitWidth
              contentHeight: threadContent.implicitHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              interactive: contentHeight > height || contentWidth > width

              Column {
                id: threadContent
                objectName: "prThreadContent"
                width: threadFlick.width
                spacing: Style.space(6)

                Text {
                  visible: root.threadDetailHunk().length > 0
                  textFormat: Text.PlainText
                  width: parent.width
                  text: strings.t("threads.detail_context").toUpperCase()
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1
                }

                Rectangle {
                  visible: root.threadDetailHunk().length > 0
                  objectName: "prThreadHunk"
                  width: parent.width
                  height: threadHunkColumn.implicitHeight + Style.space(8)
                  radius: Style.cornerRadius
                  color: Util.alpha(root.contentForeground, 0.04)
                  border.width: 1
                  border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

                  Column {
                    id: threadHunkColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Style.space(4)
                    spacing: 0

                    Repeater {
                      model: root.threadDetailHunk()
                      Rectangle {
                        required property var modelData
                        width: threadHunkColumn.width
                        height: threadHunkRow.implicitHeight + Style.space(2)
                        color: root.threadDetailIsTargetLine(modelData)
                          ? Util.alpha(root.accentColor, 0.14)
                          : (modelData.kind === "add"
                            ? Util.alpha(root.accentColor, 0.05)
                            : (modelData.kind === "del" ? Util.alpha(root.urgentColor, 0.06) : "transparent"))

                        Row {
                          id: threadHunkRow
                          spacing: Style.space(6)
                          anchors.verticalCenter: parent.verticalCenter

                          Text {
                            textFormat: Text.PlainText
                            width: Style.space(34)
                            horizontalAlignment: Text.AlignRight
                            text: modelData.newLine > 0
                              ? Commons.I18n.formatNumber(modelData.newLine)
                              : (modelData.oldLine > 0 ? Commons.I18n.formatNumber(modelData.oldLine) : "")
                            color: root.dimForeground
                            font.family: root.contentFontFamily
                            font.pixelSize: Style.font.caption
                          }
                          Text {
                            textFormat: Text.PlainText
                            width: Style.space(10)
                            text: modelData.kind === "add" ? "+"
                              : (modelData.kind === "del" ? "-"
                                : (modelData.kind === "hunk" ? "@" : (modelData.kind === "meta" ? "\\" : " ")))
                            color: modelData.kind === "add" ? root.accentColor
                              : (modelData.kind === "del" ? root.urgentColor : root.dimForeground)
                            font.family: root.contentFontFamily
                            font.pixelSize: Style.font.caption
                          }
                          Text {
                            textFormat: Text.PlainText
                            width: Math.max(0, threadHunkColumn.width - Style.space(64))
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            text: modelData.text
                            color: root.contentForeground
                            font.family: root.contentFontFamily
                            font.pixelSize: Style.font.bodySmall
                          }
                        }
                      }
                    }
                  }
                }

                Text {
                  visible: root.threadDetail !== null
                    && root.threadDetailComments().length > 0
                  textFormat: Text.PlainText
                  width: parent.width
                  text: strings.t("threads.title").toUpperCase()
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1
                }

                Text {
                  visible: root.threadDetail !== null && root.threadDetailComments().length === 0
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: strings.t("threads.detail_empty")
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                }

                Repeater {
                  model: root.threadDetailComments()
                  Rectangle {
                    id: threadCommentCard
                    required property var modelData
                    required property int index
                    objectName: "prThreadComment_" + String(index)
                    width: parent.width
                    height: threadCommentColumn.implicitHeight + Style.space(14)
                    radius: Style.cornerRadius
                    color: Util.alpha(root.contentForeground, 0.04)
                    border.width: 1
                    border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

                    Column {
                      id: threadCommentColumn
                      anchors.left: parent.left
                      anchors.right: parent.right
                      anchors.leftMargin: Style.space(8)
                      anchors.rightMargin: Style.space(8)
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: Style.space(4)

                      Row {
                        spacing: Style.space(6)
                        Text {
                          textFormat: Text.PlainText
                          text: modelData.author !== "" ? modelData.author : strings.t("detail.unknown")
                          color: root.contentForeground
                          font.family: root.contentFontFamily
                          font.pixelSize: Style.font.bodySmall
                          font.bold: true
                        }
                        Text {
                          textFormat: Text.PlainText
                          text: String(modelData.createdAt || "").replace("T", " ").replace("Z", "").slice(0, 16)
                          color: root.dimForeground
                          font.family: root.contentFontFamily
                          font.pixelSize: Style.font.caption
                        }
                      }
                      Text {
                        textFormat: Text.PlainText
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: modelData.body
                        color: root.contentForeground
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                    }
                  }
                }

                Text {
                  visible: root.threadDetail !== null
                    && root.threadDetailCommentsTotal() > root.threadDetailComments().length
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: strings.t("threads.detail_comments_more")
                    .arg(Commons.I18n.formatNumber(root.threadDetailCommentsTotal() - root.threadDetailComments().length))
                  color: root.dimForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                }
              }
            }

            Flow {
              objectName: "prThreadOverlayActions"
              width: parent.width
              spacing: Style.space(6)

              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: root.threadDetailIsResolved()
                  ? strings.t("threads.unresolve")
                  : strings.t("threads.resolve")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: !root.actionRunning && root.selectedThread !== null
                opacity: enabled ? 1 : 0.45
                onClicked: root.threadDetailResolve()
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("threads.reply")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: !root.actionRunning && root.selectedThread !== null
                opacity: enabled ? 1 : 0.45
                onClicked: root.threadDetailReply()
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("pr.open")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                onClicked: root.threadDetailOpenPr()
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("pr.copy")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                onClicked: root.threadDetailCopyLink()
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("threads.refresh")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: !root.threadDetailLoading
                opacity: enabled ? 1 : 0.45
                onClicked: {
                  var id = root.threadDetail && root.threadDetail.id
                    ? root.threadDetail.id
                    : (root.selectedThread ? root.selectedThread.id : "")
                  if (id) root.fetchThreadDetail(id)
                }
              }
            }
          }
        }
      }

      // ---- File diff overlay --------------------------------------------
      Item {
        id: fileOverlay
        objectName: "prFileDiffOverlay"
        anchors.fill: parent
        z: 60
        visible: root.fileDiffOpen

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onClicked: root.closeFileDiff()
        }

        Rectangle {
          id: fileCard
          objectName: "prFileDiffCard"
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(parent.width - Style.space(16), Style.space(620))
          height: Math.min(parent.height - Style.space(16), Style.space(620))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.width: 1
          border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) { mouse.accepted = true }
          }

          Column {
            id: fileColumn
            anchors.fill: parent
            anchors.margins: Style.space(10)
            spacing: Style.space(6)

            Row {
              id: fileHeader
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                width: Math.max(0, parent.width - fileCloseButton.width - Style.space(8))
                elide: Text.ElideMiddle
                text: root.fileDiffPath
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Button {
                id: fileCloseButton
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("file.close")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                onClicked: root.closeFileDiff()
              }
            }

            Text {
              id: fileHint
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: strings.t("file.diff_hint")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }

            Text {
              visible: root.fileDiffLoading && root.fileDiff === null
              textFormat: Text.PlainText
              text: strings.t("file.loading")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              visible: root.fileDiffError !== "" && root.fileDiff === null
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.fileDiffError !== "" ? strings.t("error." + root.fileDiffError) : ""
              color: root.urgentColor
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              visible: root.fileDiff !== null && root.fileDiff.lines.length === 0
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: strings.t("file.no_diff")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Flickable {
              id: diffFlick
              width: parent.width
              height: Math.max(Style.space(100),
                fileCard.height - fileHeader.implicitHeight - fileHint.implicitHeight
                - fileComposeBox.height - Style.space(64))
              contentWidth: diffColumn.implicitWidth
              contentHeight: diffColumn.implicitHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              interactive: contentHeight > height || contentWidth > width

              Column {
                id: diffColumn
                width: implicitWidth
                spacing: 0

                Repeater {
                  model: root.fileDiff && root.fileDiff.lines ? root.fileDiff.lines : []
                  Rectangle {
                    required property int index
                    required property var modelData
                    width: Math.max(diffFlick.width, diffLineRow.implicitWidth + Style.space(20))
                    height: diffLineRow.implicitHeight + Style.space(4)
                    color: index === root.fileDiffCursor
                      ? Util.alpha(root.accentColor, 0.24)
                      : (root.fileDiffSelected(index)
                        ? Util.alpha(root.accentColor, 0.16)
                        : (modelData.kind === "add"
                          ? Util.alpha(root.accentColor, 0.06)
                          : (modelData.kind === "del"
                            ? Util.alpha(root.urgentColor, 0.08)
                            : "transparent")))

                    Row {
                      id: diffLineRow
                      spacing: Style.space(8)
                      anchors.verticalCenter: parent.verticalCenter

                      Text {
                        textFormat: Text.PlainText
                        width: Style.space(34)
                        horizontalAlignment: Text.AlignRight
                        text: modelData.newLine > 0
                          ? Commons.I18n.formatNumber(modelData.newLine)
                          : (modelData.oldLine > 0 ? Commons.I18n.formatNumber(modelData.oldLine) : "")
                        color: root.dimForeground
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.caption
                      }
                      Text {
                        textFormat: Text.PlainText
                        width: Style.space(12)
                        text: modelData.kind === "add" ? "+"
                          : (modelData.kind === "del" ? "-"
                            : (modelData.kind === "hunk" ? "@" : (modelData.kind === "meta" ? "\\" : " ")))
                        color: modelData.kind === "add" ? root.accentColor
                          : (modelData.kind === "del" ? root.urgentColor : root.dimForeground)
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                      Text {
                        textFormat: Text.PlainText
                        text: modelData.text
                        color: root.contentForeground
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.bodySmall
                      }
                    }

                    MouseArea {
                      anchors.fill: parent
                      enabled: root.fileDiffLineCommentable(index)
                      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                      onClicked: function(mouse) {
                        var extend = (mouse.modifiers & Qt.ShiftModifier) !== 0
                        root.selectFileDiffLine(index, extend)
                      }
                      onDoubleClicked: {
                        root.selectFileDiffLine(index, false)
                        root.startFileCompose()
                      }
                    }
                  }
                }
              }
            }

            Rectangle {
              id: fileComposeBox
              visible: root.fileComposeOpen
              width: parent.width
              height: root.fileComposeOpen ? fileComposeColumn.implicitHeight + Style.space(16) : 0
              radius: Style.cornerRadius
              color: Util.alpha(root.accentColor, 0.12)
              border.width: 1
              border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

              Column {
                id: fileComposeColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(6)

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  elide: Text.ElideRight
                  text: root.fileComposeTitle()
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }
                Controls.TextArea {
                  id: fileComposeArea
                  width: parent.width
                  height: Style.space(68)
                  placeholderText: strings.t("compose.inline_placeholder")
                  placeholderTextColor: Util.alpha(root.contentForeground, 0.5)
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.body
                  wrapMode: TextEdit.Wrap
                  background: Rectangle {
                    color: Util.alpha(root.contentForeground, 0.04)
                    border.width: 1
                    border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)
                    radius: Style.cornerRadius
                  }
                  onTextChanged: {
                    if (root.fileComposeText !== text) root.fileComposeText = text
                  }
                  Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                      root.fileComposeOpen = false
                      root.fileComposeText = ""
                      event.accepted = true
                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        && (event.modifiers & Qt.ControlModifier)) {
                      root.submitFileCompose()
                      event.accepted = true
                    }
                  }
                }
                Row {
                  spacing: Style.space(6)
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("compose.submit")
                    selected: true
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning && root.fileComposeText.trim() !== ""
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.submitFileCompose()
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("compose.cancel")
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: {
                      root.fileComposeOpen = false
                      root.fileComposeText = ""
                    }
                  }
                }
              }
            }

            Text {
              textFormat: Text.PlainText
              visible: root.fileDiff && root.fileDiff.linesTruncated
              width: parent.width
              elide: Text.ElideRight
              text: strings.t("file.truncated")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }
      }

      // ---- Action / alert overlay ---------------------------------------
      Item {
        id: resourceOverlay
        objectName: "prResourceOverlay"
        anchors.fill: parent
        z: 62
        visible: root.resourceOpen

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onClicked: root.closeResource()
        }

        Rectangle {
          id: resourceCard
          objectName: "prResourceCard"
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(parent.width - Style.space(16), Style.space(620))
          height: Math.min(parent.height - Style.space(16), Style.space(560))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.width: 1
          border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: function(mouse) { mouse.accepted = true }
          }

          Column {
            id: resourceColumn
            anchors.fill: parent
            anchors.margins: Style.space(10)
            spacing: Style.space(6)

            Row {
              id: resourceHeader
              width: parent.width
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                width: Math.max(0, parent.width - resourceCloseButton.width - Style.space(8))
                elide: Text.ElideRight
                text: root.resourcePr ? root.resourcePr.title : ""
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Button {
                id: resourceCloseButton
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("file.close")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                onClicked: root.closeResource()
              }
            }

            Text {
              id: resourceSub
              textFormat: Text.PlainText
              width: parent.width
              elide: Text.ElideRight
              text: {
                if (!root.resourcePr) return ""
                if (root.resourceKind === "action") {
                  return root.resourcePr.repo + " · "
                    + (root.resourcePr.workflow || "run") + " · " + root.statusText(root.resourcePr)
                }
                return root.resourcePr.repo + "#" + Commons.I18n.formatNumber(root.resourcePr.number)
                  + " · " + strings.t("alerts.kind." + (root.resourcePr.alertKind || "dependabot"))
                  + " · " + root.statusText(root.resourcePr)
              }
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Text {
              id: resourceHint
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: strings.t("resource.hint")
              color: root.dimForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }

            Column {
              visible: root.resourceKind === "action"
              width: parent.width
              spacing: Style.space(4)

              Text {
                visible: root.actionDetailLoading && root.actionDetail === null
                textFormat: Text.PlainText
                text: strings.t("action_detail.loading")
                color: root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                visible: root.actionDetailError !== "" && root.actionDetail === null
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.actionDetailError !== "" ? strings.t("error." + root.actionDetailError) : ""
                color: root.urgentColor
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Flickable {
                id: jobsFlick
                visible: root.actionDetail !== null
                width: parent.width
                height: Math.max(Style.space(80),
                  resourceCard.height - resourceHeader.implicitHeight - resourceSub.implicitHeight
                  - resourceHint.implicitHeight - resourceActions.height - resourceConfirmBox.height
                  - Style.space(80))
                contentWidth: width
                contentHeight: jobsColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                Column {
                  id: jobsColumn
                  width: jobsFlick.width
                  spacing: Style.space(4)
                  Repeater {
                    model: root.actionDetail ? root.actionDetail.jobs : []
                    Rectangle {
                      required property var modelData
                      width: jobsColumn.width
                      height: jobRow.implicitHeight + Style.space(8)
                      radius: Style.cornerRadius
                      color: Util.alpha(root.contentForeground, 0.04)

                      Row {
                        id: jobRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: Style.space(8)
                        anchors.rightMargin: Style.space(8)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Style.space(8)
                        Rectangle {
                          width: Style.space(7)
                          height: width
                          radius: width / 2
                          anchors.verticalCenter: parent.verticalCenter
                          color: root.statusColor(modelData.state)
                        }
                        Text {
                          textFormat: Text.PlainText
                          width: Math.max(0, parent.width - jobStateText.width - Style.space(16))
                          elide: Text.ElideRight
                          text: modelData.name
                          color: root.contentForeground
                          font.family: root.contentFontFamily
                          font.pixelSize: Style.font.bodySmall
                        }
                        Text {
                          id: jobStateText
                          textFormat: Text.PlainText
                          text: root.statusText({ status: modelData.state })
                          color: root.dimForeground
                          font.family: root.contentFontFamily
                          font.pixelSize: Style.font.caption
                        }
                      }
                      MouseArea {
                        anchors.fill: parent
                        enabled: modelData.url !== ""
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.openUrl(modelData.url)
                      }
                    }
                  }
                }
              }
            }

            Column {
              visible: root.resourceKind === "alert"
              width: parent.width
              spacing: Style.space(4)
              Text {
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.resourcePr
                  ? strings.t("alerts.severity." + (root.resourcePr.severity || "medium"))
                    + " · " + strings.t("pr.updated").arg(root.ageText(root.resourcePr.updatedAt))
                  : ""
                color: root.resourcePr && (root.resourcePr.severity === "critical" || root.resourcePr.severity === "high")
                  ? root.urgentColor : root.dimForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            Row {
              id: resourceActions
              width: parent.width
              spacing: Style.space(6)
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                text: strings.t("resource.open")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: root.resourcePr !== null
                opacity: enabled ? 1 : 0.45
                onClicked: if (root.resourcePr) root.openUrl(root.resourcePr.url)
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                visible: root.resourceKind === "action"
                text: strings.t("action_detail.rerun_failed")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: !root.actionRunning && root.actionDetail !== null
                  && root.actionDetail.jobs.some(function(job) { return job.state === "failed" })
                opacity: enabled ? 1 : 0.45
                onClicked: root.startResourceRerunFailed()
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                visible: root.resourceKind === "alert" && root.resourcePr !== null && root.platformSetting !== "gitlab"
                text: strings.t("alerts.dismiss")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: !root.actionRunning
                opacity: enabled ? 1 : 0.45
                onClicked: root.startAlertConfirm("dismissed")
              }
              Button {
                Accessible.role: Accessible.Button
                Accessible.name: text !== "" ? text : tooltipText
                visible: root.resourceKind === "alert" && root.resourcePr !== null
                text: strings.t("alerts.reopen")
                fontSize: Style.font.bodySmall
                bordered: true
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                enabled: !root.actionRunning
                opacity: enabled ? 1 : 0.45
                onClicked: root.startAlertConfirm("open")
              }
            }

            Rectangle {
              id: resourceConfirmBox
              visible: root.confirmMode !== ""
              width: parent.width
              height: visible ? resourceConfirmColumn.implicitHeight + Style.space(16) : 0
              radius: Style.cornerRadius
              color: Util.alpha(root.accentColor, 0.12)
              border.width: 1
              border.color: Style.hoverBorderFor(root.contentForeground, root.accentColor)

              Column {
                id: resourceConfirmColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(6)
                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.confirmText()
                  color: root.contentForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }
                Row {
                  spacing: Style.space(6)
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("confirm.button")
                    selected: true
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    enabled: !root.actionRunning
                    opacity: enabled ? 1 : 0.45
                    onClicked: root.executeConfirm()
                  }
                  Button {
                    Accessible.role: Accessible.Button
                    Accessible.name: text !== "" ? text : tooltipText
                    text: strings.t("confirm.cancel")
                    fontSize: Style.font.bodySmall
                    bordered: true
                    foreground: root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.cancelConfirm()
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
