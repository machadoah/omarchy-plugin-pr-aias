// Pure logic for the PRs plugin: parsing, sorting, bar summary and merge rules.
// No QML imports, so tests/model.test.mjs can exercise it with plain Node.

var REPO_RE = /^[A-Za-z0-9][A-Za-z0-9-]{0,38}(?:\/[A-Za-z0-9._-]{1,100}){1,4}$/
var HOST_RE = /^(?=.{1,253}$)(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/
var SHA_RE = /^[0-9a-f]{40}$/
var RECENT_WINDOW_HOURS = 72
var RECENT_MAX_ITEMS = 10
var DOCKET_DEFAULT_DUE_HOURS = 24
var EVENT_KINDS = { review_request: true, ci_failed: true, ready: true }
var ERROR_CODES = {
  gh_missing: true,
  local_error: true,
  mcp_disabled: true,
  mcp_unauthorized: true,
  not_authenticated: true,
  rate_limited: true,
  timeout: true,
  api_error: true,
  action_failed: true,
  not_found: true,
  bad_request: true
}

function toArray(value) {
  return Array.isArray(value) ? value : []
}

function toInt(value, fallback) {
  var n = Number(value)
  if (!isFinite(n)) return fallback
  n = Math.floor(n)
  return n < 0 ? fallback : n
}

function clip(value, limit) {
  var text = value === undefined || value === null ? "" : String(value)
  return text.length > limit ? text.slice(0, limit) : text
}

function toIntClamped(value, minimum, maximum, fallback) {
  var n = Number(value)
  if (!isFinite(n)) return fallback
  n = Math.floor(n)
  if (n < minimum) return minimum
  if (n > maximum) return maximum
  return n
}

function normalizeRateLimit(raw) {
  if (!raw || typeof raw !== "object") return null
  var out = {
    limit: toIntClamped(raw.limit, 0, 100000000, 0),
    remaining: toIntClamped(raw.remaining, 0, 100000000, 0),
    resetAt: clip(raw.resetAt, 40)
  }
  if (raw.cost !== undefined && raw.cost !== null) {
    out.cost = toIntClamped(raw.cost, 0, 1000000, 0)
  }
  if (raw.resource) out.resource = clip(raw.resource, 40)
  if (out.limit <= 0 && out.remaining <= 0 && !out.resetAt) return null
  return out
}

function validRepo(value) {
  var repo = String(value || "").trim()
  if (repo.indexOf("..") >= 0) return ""
  return REPO_RE.test(repo) ? repo : ""
}

function validHost(value) {
  var text = String(value || "").trim().toLowerCase()
  if (!text || text.indexOf("://") >= 0 || text.indexOf("/") >= 0 || text.indexOf(":") >= 0) return ""
  if (/\s/.test(text)) return ""
  return HOST_RE.test(text) ? text : ""
}

function defaultHostFor(platform) {
  return "github.com"
}

function validUrl(value, host, platform) {
  var cleanHost = validHost(host) || "github.com"
  var url = String(value || "").trim()
  var prefix = "https://" + cleanHost + "/"
  if (url.indexOf(prefix) !== 0) return ""
  var rest = url.slice(prefix.length)
  if (rest.indexOf("..") >= 0) return ""
  var pattern = /^[A-Za-z0-9._-]+(?:\/[A-Za-z0-9._-]+)+\/pull\/[0-9]+$/
  return pattern.test(rest) ? url : ""
}

function validCheckUrl(value, host) {
  var cleanHost = validHost(host) || "github.com"
  var url = String(value || "").trim()
  var prefix = "https://" + cleanHost + "/"
  if (url.indexOf(prefix) !== 0) return ""
  var rest = url.slice(prefix.length)
  return /^[A-Za-z0-9._/-]{1,400}$/.test(rest) ? url : ""
}

function validItemUrl(value, host, platform) {
  var cleanHost = validHost(host) || "github.com"
  var url = String(value || "").trim()
  var prefix = "https://" + cleanHost + "/"
  if (url.indexOf(prefix) !== 0) return ""
  var rest = url.slice(prefix.length)
  if (rest.indexOf("..") >= 0) return ""
  var pattern = /^[A-Za-z0-9._-]+(?:\/[A-Za-z0-9._-]+)+\/(?:pull|issues|releases|discussions|check-suites)\/[0-9]+$/
  return pattern.test(rest) ? url : ""
}

function normalChecks(raw) {
  var src = raw && typeof raw === "object" ? raw : {}
  var passed = toInt(src.passed, 0)
  var failed = toInt(src.failed, 0)
  var pending = toInt(src.pending, 0)
  var total = passed + failed + pending
  var state = String(src.state || "")
  if (["success", "failure", "pending", "none"].indexOf(state) < 0) {
    if (failed > 0) state = "failure"
    else if (pending > 0) state = "pending"
    else if (passed > 0) state = "success"
    else state = "none"
  }
  return { state: state, total: total, passed: passed, failed: failed, pending: pending }
}

function normalizePr(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  if (!repo || number <= 0) return null
  var url = validUrl(raw.url, host, platform)
  if (!url) return null
  var sha = String(raw.headSha || "").toLowerCase()
  return {
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    url: url,
    isDraft: raw.isDraft === true,
    isPrivate: raw.isPrivate === true,
    author: clip(raw.author, 100),
    reviewDecision: clip(raw.reviewDecision, 32),
    mergeable: clip(raw.mergeable, 32),
    mergeStateStatus: clip(raw.mergeStateStatus, 32),
    headRef: clip(raw.headRef, 200),
    baseRef: clip(raw.baseRef, 200),
    headSha: SHA_RE.test(sha) ? sha : "",
    createdAt: clip(raw.createdAt, 40),
    updatedAt: clip(raw.updatedAt, 40),
    checks: normalChecks(raw.checks)
  }
}

function normalizeList(raw, host, platform) {
  var out = []
  var list = toArray(raw)
  for (var i = 0; i < list.length; i++) {
    var pr = normalizePr(list[i], host, platform)
    if (pr) out.push(pr)
  }
  return out
}

function normalizeEvent(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var kind = String(raw.kind || "")
  if (!EVENT_KINDS[kind]) return null
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  var url = validUrl(raw.url, host, platform)
  if (!repo || number <= 0 || !url) return null
  return {
    kind: kind,
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    private: raw.private === true,
    url: url
  }
}

function normalizeEvents(raw, host, platform) {
  var out = []
  var list = toArray(raw)
  for (var i = 0; i < list.length; i++) {
    var ev = normalizeEvent(list[i], host, platform)
    if (ev) out.push(ev)
    if (out.length >= 20) break
  }
  return out
}

function normalizedError(raw) {
  var code = String(raw || "")
  if (!ERROR_CODES[code]) code = "api_error"
  return code
}

function normalizeInboxItem(raw, defaultKind, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var kind = String(raw.kind || defaultKind || "")
  if (["notification", "mention", "assigned", "authored"].indexOf(kind) < 0) return null
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  var url = validItemUrl(raw.url, host, platform)
  if (!repo || number <= 0 || !url) return null
  var type = String(raw.type || "")
  if (["issue", "pr", "other"].indexOf(type) < 0) type = "other"
  var rawId = clip(raw.id, 100)
  if (kind === "notification") {
    if (!/^[0-9]{1,100}$/.test(rawId)) return null
    if (raw.unread === false) return null
  }
  var rawThreadId = clip(raw.threadId, 100)
  if (!/^[0-9]{1,100}$/.test(rawThreadId)) {
    rawThreadId = /^[0-9]{1,100}$/.test(rawId) ? rawId : ""
  }
  var id = kind === "notification"
    ? "inbox:notification:" + rawId
    : "inbox:" + kind + ":" + repo + "#" + number
  return {
    id: id,
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    url: url,
    kind: kind,
    type: type,
    reason: clip(raw.reason, 40),
    threadId: rawThreadId,
    isPrivate: raw.isPrivate === true,
    unread: raw.unread === true,
    author: clip(raw.author, 100),
    state: clip(raw.state, 32),
    createdAt: clip(raw.createdAt, 40),
    updatedAt: clip(raw.updatedAt, 40),
    inbox: true
  }
}

function normalizeInboxList(raw, kind, host, platform) {
  var out = []
  var list = toArray(raw)
  var seen = {}
  for (var i = 0; i < list.length; i++) {
    var item = normalizeInboxItem(list[i], kind, host, platform)
    if (!item || seen[item.id]) continue
    seen[item.id] = true
    out.push(item)
    if (out.length >= 100) break
  }
  return out
}

function normalizeInbox(raw, host, platform) {
  var src = raw && typeof raw === "object" ? raw : {}
  var notifications = normalizeInboxList(src.notifications, "notification", host, platform)
  var mentions = normalizeInboxList(src.mentions, "mention", host, platform)
  var assigned = normalizeInboxList(src.assigned, "assigned", host, platform)
  return {
    notifications: notifications,
    mentions: mentions,
    assigned: assigned,
    totalNotifications: Math.max(toInt(src.totalNotifications, notifications.length), notifications.length),
    totalMentions: Math.max(toInt(src.totalMentions, mentions.length), mentions.length),
    totalAssigned: Math.max(toInt(src.totalAssigned, assigned.length), assigned.length),
    notificationsTruncated: src.notificationsTruncated === true,
    mentionsTruncated: src.mentionsTruncated === true,
    assignedTruncated: src.assignedTruncated === true,
    warning: src.warning ? normalizedError(src.warning) : ""
  }
}

function normalizeRecentItem(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  var url = validUrl(raw.url, host, platform)
  if (!repo || number <= 0 || !url) return null
  var mergedAt = clip(raw.mergedAt, 40)
  var closedAt = clip(raw.closedAt, 40)
  return {
    id: "recent:" + repo + "#" + number,
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    url: url,
    kind: "recent",
    type: "pr",
    state: clip(raw.state, 32),
    merged: raw.merged === true || mergedAt !== "",
    mergedAt: mergedAt,
    closedAt: closedAt,
    isPrivate: raw.isPrivate === true,
    author: clip(raw.author, 100),
    createdAt: clip(raw.createdAt, 40),
    updatedAt: clip(raw.updatedAt, 40),
    recent: true
  }
}

function normalizeRecentList(raw, host, platform) {
  var out = []
  var list = toArray(raw)
  var seen = {}
  for (var i = 0; i < list.length; i++) {
    var item = normalizeRecentItem(list[i], host, platform)
    if (!item || seen[item.id]) continue
    seen[item.id] = true
    out.push(item)
    if (out.length >= 20) break
  }
  return out
}

function normalizeAccounts(raw) {
  var out = []
  var list = toArray(raw)
  var seen = {}
  for (var i = 0; i < list.length; i++) {
    var entry = list[i]
    if (!entry || typeof entry !== "object") continue
    var rawHost = entry.host
    var host = rawHost === undefined || rawHost === null || rawHost === ""
      ? "github.com"
      : validHost(rawHost)
    if (!host) continue
    var login = clip(entry.login, 100)
    if (!login) continue
    var key = host + "/" + login.toLowerCase()
    if (seen[key]) continue
    seen[key] = true
    out.push({
      platform: "github",
      host: host,
      login: login,
      active: entry.active === true
    })
    if (out.length >= 20) break
  }
  return out
}

function parseList(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return {
      ok: false,
      error: normalizedError(doc.error),
      message: clip(doc.message, 240),
      retryAt: clip(doc.retryAt, 40),
      retrySeconds: toIntClamped(doc.retrySeconds, 0, 86400, 0)
    }
  }
  var platform = "github"
  var host = validHost(doc.host) || "github.com"
  var authored = normalizeList(doc.authored, host, platform)
  var reviews = normalizeList(doc.reviewRequests, host, platform)
  var issues = normalizeInboxList(doc.issues, "authored", host, platform)
  var recent = normalizeRecentList(doc.recent, host, platform)
  var warning = doc.warning ? normalizedError(doc.warning) : ""
  return {
    ok: true,
    data: {
      platform: platform,
      host: host,
      account: clip(doc.account, 100),
      accounts: normalizeAccounts(doc.accounts),
      viewer: clip(doc.viewer, 100),
      generatedAt: clip(doc.generatedAt, 40),
      authored: authored,
      reviewRequests: reviews,
      issues: issues,
      totalAuthored: Math.max(toInt(doc.totalAuthored, 0), authored.length),
      totalReviewRequests: Math.max(toInt(doc.totalReviewRequests, 0), reviews.length),
      totalIssues: Math.max(toInt(doc.totalIssues, 0), issues.length),
      issuesTruncated: doc.issuesTruncated === true,
      events: normalizeEvents(doc.events, host, platform),
      eventsMore: toInt(doc.eventsMore, 0),
      cacheHit: doc.cacheHit === true,
      stale: doc.stale === true,
      partial: doc.partial === true,
      warning: warning,
      retryAt: clip(doc.retryAt, 40),
      retrySeconds: toIntClamped(doc.retrySeconds, 0, 86400, 0),
      rateLimit: normalizeRateLimit(doc.rateLimit),
      queryWarning: doc.queryWarning === "invalid_query" ? "invalid_query" : "",
      inbox: normalizeInbox(doc.inbox, host, platform),
      recent: recent,
      totalRecent: Math.max(toInt(doc.totalRecent, 0), recent.length),
      recentTruncated: doc.recentTruncated === true,
      snoozedCount: Math.max(0, toInt(doc.snoozedCount, 0)),
      snoozedHidden: Math.max(0, toInt(doc.snoozedHidden, 0))
    }
  }
}

function normalizeExtrasAction(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var repo = validRepo(raw.repo)
  var runId = toInt(raw.runId || raw.number, 0)
  if (!repo || runId <= 0) return null
  var state = String(raw.actionState || "")
  if (["failing", "running", "passing", "none"].indexOf(state) < 0) state = "none"
  var url = validCheckUrl(raw.url, host)
  return {
    id: "action:" + repo + "#" + runId,
    repo: repo,
    number: runId,
    runId: runId,
    title: clip(raw.title, 300) || clip(raw.workflow, 200) || ("run #" + runId),
    workflow: clip(raw.workflow, 200),
    branch: clip(raw.branch, 200),
    status: clip(raw.status, 32),
    conclusion: clip(raw.conclusion, 32),
    actionState: state,
    status: state,
    url: url,
    kind: "action",
    type: "action",
    isPrivate: raw.isPrivate === true,
    updatedAt: clip(raw.updatedAt || raw.createdAt, 40),
    createdAt: clip(raw.createdAt, 40),
    action: true
  }
}

function normalizeExtrasAlert(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  if (!repo || number <= 0) return null
  var kind = clip(raw.alertKind || raw.type, 40)
  if (["dependabot", "code_scanning", "secret_scanning", "vulnerability"].indexOf(kind) < 0) kind = "dependabot"
  var severity = String(raw.severity || "").toLowerCase()
  if (["critical", "high", "medium", "low"].indexOf(severity) < 0) severity = "medium"
  var url = validCheckUrl(raw.url, host)
  return {
    id: "alert:" + repo + "#" + kind + "#" + number,
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    severity: severity,
    alertKind: kind,
    status: severity === "critical" || severity === "high" ? "failing" : "running",
    url: url,
    kind: "alert",
    type: kind,
    isPrivate: raw.isPrivate === true,
    updatedAt: clip(raw.updatedAt || raw.createdAt, 40),
    createdAt: clip(raw.createdAt, 40),
    alert: true
  }
}

function normalizeExtrasRepo(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var repo = validRepo(raw.repo)
  if (!repo) return null
  var releaseRaw = raw.release && typeof raw.release === "object" ? raw.release : {}
  var commitRaw = raw.commit && typeof raw.commit === "object" ? raw.commit : {}
  var sha = String(commitRaw.sha || "").toLowerCase()
  return {
    repo: repo,
    isPrivate: raw.isPrivate === true,
    pushedAt: clip(raw.pushedAt, 40),
    release: {
      name: clip(releaseRaw.name, 200),
      tag: clip(releaseRaw.tag, 120),
      publishedAt: clip(releaseRaw.publishedAt, 40),
      url: validCheckUrl(releaseRaw.url, host)
    },
    commit: {
      branch: clip(commitRaw.branch, 120),
      sha: SHA_RE.test(sha) ? sha : "",
      message: clip(commitRaw.message, 240),
      date: clip(commitRaw.date, 40),
      url: validCheckUrl(commitRaw.url, host)
    }
  }
}

function normalizeContributions(raw) {
  var src = raw && typeof raw === "object" ? raw : {}
  var weeks = []
  var rawWeeks = toArray(src.weeks)
  for (var i = 0; i < rawWeeks.length && weeks.length < 8; i++) {
    var days = []
    var rawDays = toArray(rawWeeks[i] && rawWeeks[i].days)
    for (var j = 0; j < rawDays.length && days.length < 7; j++) {
      var day = rawDays[j]
      if (!day || typeof day !== "object") continue
      days.push({
        date: clip(day.date, 20),
        count: toIntClamped(day.count, 0, 10000, 0)
      })
    }
    if (days.length > 0) weeks.push({ days: days })
  }
  return {
    total: toInt(src.total, 0),
    weeks: weeks,
    from: clip(src.from, 40),
    to: clip(src.to, 40)
  }
}

function parseExtras(raw, host, platform) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return {
      ok: false,
      error: normalizedError(doc.error),
      message: clip(doc.message, 240)
    }
  }
  var cleanPlatform = "github"
  var cleanHost = validHost(doc.host) || validHost(host) || "github.com"
  var actions = []
  var rawActions = doc.actions && typeof doc.actions === "object" ? toArray(doc.actions.items) : []
  for (var a = 0; a < rawActions.length && actions.length < 12; a++) {
    var action = normalizeExtrasAction(rawActions[a], cleanHost, cleanPlatform)
    if (action) actions.push(action)
  }
  var alerts = []
  var rawAlerts = doc.alerts && typeof doc.alerts === "object" ? toArray(doc.alerts.items) : []
  for (var b = 0; b < rawAlerts.length && alerts.length < 20; b++) {
    var alert = normalizeExtrasAlert(rawAlerts[b], cleanHost, cleanPlatform)
    if (alert) alerts.push(alert)
  }
  var alertSummaryRaw = doc.alerts && typeof doc.alerts === "object" && doc.alerts.summary && typeof doc.alerts.summary === "object"
    ? doc.alerts.summary : {}
  var alertSummary = {
    critical: toInt(alertSummaryRaw.critical, 0),
    high: toInt(alertSummaryRaw.high, 0),
    medium: toInt(alertSummaryRaw.medium, 0),
    low: toInt(alertSummaryRaw.low, 0),
    total: toInt(alertSummaryRaw.total, alerts.length)
  }
  var repos = []
  var rawRepos = toArray(doc.repos)
  for (var c = 0; c < rawRepos.length && repos.length < 6; c++) {
    var repo = normalizeExtrasRepo(rawRepos[c], cleanHost, cleanPlatform)
    if (repo) repos.push(repo)
  }
  return {
    ok: true,
    data: {
      platform: cleanPlatform,
      host: cleanHost,
      account: clip(doc.account, 100),
      generatedAt: clip(doc.generatedAt, 40),
      cacheHit: doc.cacheHit === true,
      stale: doc.stale === true,
      warning: doc.warning ? normalizedError(doc.warning) : "",
      rateLimit: normalizeRateLimit(doc.rateLimit),
      actions: {
        items: actions,
        total: Math.max(toInt(doc.actions && doc.actions.total, actions.length), actions.length),
        truncated: !!(doc.actions && doc.actions.truncated === true),
        warning: doc.actions && doc.actions.warning ? normalizedError(doc.actions.warning) : ""
      },
      alerts: {
        items: alerts,
        total: Math.max(alertSummary.total, alerts.length),
        summary: alertSummary,
        truncated: !!(doc.alerts && doc.alerts.truncated === true),
        warning: doc.alerts && doc.alerts.warning ? normalizedError(doc.alerts.warning) : ""
      },
      repos: repos,
      contributions: normalizeContributions(doc.contributions)
    }
  }
}

function parseFileDiff(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return {
      ok: false,
      error: normalizedError(doc.error),
      message: clip(doc.message, 240)
    }
  }
  var file = doc.file && typeof doc.file === "object" ? doc.file : {}
  var path = clip(file.path, 300)
  if (!path) return { ok: false, error: "api_error", message: "" }
  var lines = []
  var rawLines = toArray(file.lines)
  for (var i = 0; i < rawLines.length && lines.length < 800; i++) {
    var line = rawLines[i]
    if (!line || typeof line !== "object") continue
    var kind = String(line.kind || "ctx")
    if (["add", "del", "ctx", "hunk", "meta"].indexOf(kind) < 0) kind = "ctx"
    lines.push({
      kind: kind,
      oldLine: toInt(line.oldLine, 0),
      newLine: toInt(line.newLine, 0),
      text: clip(line.text, 400)
    })
  }
  return {
    ok: true,
    file: {
      repo: clip(file.repo, 200),
      number: toInt(file.number, 0),
      path: path,
      changeType: clip(file.changeType, 20) || "MODIFIED",
      additions: toInt(file.additions, 0),
      deletions: toInt(file.deletions, 0),
      lines: lines,
      linesTruncated: file.linesTruncated === true
    }
  }
}

function normalizeIssue(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var cleanPlatform = "github"
  var cleanHost = validHost(host) || validHost(raw.host) || "github.com"
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  var url = validItemUrl(raw.url, cleanHost, cleanPlatform)
  if (!repo || number <= 0 || !url) return null
  var labels = []
  var rawLabels = toArray(raw.labels)
  for (var i = 0; i < rawLabels.length && labels.length < 20; i++) {
    var label = clip(rawLabels[i], 60)
    if (label) labels.push(label)
  }
  var assignees = []
  var rawAssignees = toArray(raw.assignees)
  for (var j = 0; j < rawAssignees.length && assignees.length < 10; j++) {
    var assignee = clip(rawAssignees[j], 100)
    if (assignee) assignees.push(assignee)
  }
  var comments = []
  var rawComments = toArray(raw.comments)
  for (var k = 0; k < rawComments.length && comments.length < 20; k++) {
    var comment = rawComments[k]
    if (!comment || typeof comment !== "object") continue
    var author = clip(comment.author, 100)
    var body = clip(comment.body, 500)
    if (!author && !body) continue
    comments.push({
      author: author,
      body: body,
      createdAt: clip(comment.createdAt, 40)
    })
  }
  var availableLabels = []
  var rawAvailableLabels = toArray(raw.availableLabels)
  for (var al = 0; al < rawAvailableLabels.length && availableLabels.length < 50; al++) {
    var availableLabel = clip(rawAvailableLabels[al], 60)
    if (availableLabel) availableLabels.push(availableLabel)
  }
  var availableAssignees = []
  var rawAvailableAssignees = toArray(raw.availableAssignees)
  for (var aa = 0; aa < rawAvailableAssignees.length && availableAssignees.length < 30; aa++) {
    var availableAssignee = clip(rawAvailableAssignees[aa], 100)
    if (availableAssignee) availableAssignees.push(availableAssignee)
  }
  var timeline = []
  var rawTimeline = toArray(raw.timeline)
  for (var tl = 0; tl < rawTimeline.length && timeline.length < 20; tl++) {
    var event = rawTimeline[tl]
    if (!event || typeof event !== "object") continue
    var eventKind = String(event.kind || "comment")
    if (["comment", "closed", "reopened", "labeled"].indexOf(eventKind) < 0) eventKind = "comment"
    timeline.push({
      kind: eventKind,
      author: clip(event.author, 100),
      body: clip(event.body, 300),
      createdAt: clip(event.createdAt, 40)
    })
  }
  return {
    platform: cleanPlatform,
    host: cleanHost,
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    url: url,
    body: clip(raw.body, 800),
    state: clip(raw.state, 32),
    stateReason: clip(raw.stateReason, 32),
    isPrivate: raw.isPrivate === true,
    author: clip(raw.author, 100),
    createdAt: clip(raw.createdAt, 40),
    updatedAt: clip(raw.updatedAt, 40),
    labels: labels,
    assignees: assignees,
    comments: comments,
    commentsTotal: Math.max(toInt(raw.commentsTotal, comments.length), comments.length),
    availableLabels: availableLabels,
    availableAssignees: availableAssignees,
    timeline: timeline
  }
}

function parseIssue(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return {
      ok: false,
      error: normalizedError(doc.error),
      message: clip(doc.message, 240)
    }
  }
  var issue = normalizeIssue(doc.issue)
  if (!issue) return { ok: false, error: "api_error", message: "" }
  return { ok: true, issue: issue }
}

function normalizeDetail(raw, host, platform) {
  if (!raw || typeof raw !== "object") return null
  var cleanPlatform = "github"
  var cleanHost = validHost(host) || validHost(raw.host) || "github.com"
  var repo = validRepo(raw.repo)
  var number = toInt(raw.number, 0)
  var url = validUrl(raw.url, cleanHost, cleanPlatform)
  if (!repo || number <= 0 || !url) return null
  var sha = String(raw.headSha || "").toLowerCase()
  var checksRaw = raw.checks && typeof raw.checks === "object" ? raw.checks : {}
  var items = []
  var rawItems = toArray(checksRaw.items)
  for (var i = 0; i < rawItems.length; i++) {
    var item = rawItems[i]
    if (!item || typeof item !== "object") continue
    var name = clip(item.name, 200)
    var state = String(item.state || "")
    if (!name || ["failed", "pending", "passed"].indexOf(state) < 0) continue
    items.push({
      name: name,
      state: state,
      raw: clip(item.raw, 32),
      url: validCheckUrl(item.url, cleanHost)
    })
    if (items.length >= 60) break
  }
  var reviewers = []
  var rawReviewers = toArray(raw.reviewers)
  for (var r = 0; r < rawReviewers.length; r++) {
    var rev = rawReviewers[r]
    if (!rev || typeof rev !== "object") continue
    var login = clip(rev.login, 100)
    var rstate = clip(rev.state, 32)
    if (!login || !rstate) continue
    reviewers.push({ login: login, state: rstate })
  }
  var reviewDetails = []
  var rawReviewDetails = toArray(raw.reviewDetails)
  for (var rd = 0; rd < rawReviewDetails.length; rd++) {
    var review = rawReviewDetails[rd]
    if (!review || typeof review !== "object") continue
    var reviewId = clip(review.id, 200)
    if (!/^[A-Za-z0-9_=+\/-]{3,200}$/.test(reviewId)) continue
    var reviewState = clip(review.state, 32).toUpperCase()
    if (reviewState === "") reviewState = "COMMENTED"
    reviewDetails.push({
      id: reviewId,
      author: clip(review.author, 100),
      state: reviewState,
      submittedAt: clip(review.submittedAt, 40),
      body: clip(review.body, 500)
    })
    if (reviewDetails.length >= 20) break
  }
  var requested = []
  var rawRequested = toArray(raw.reviewRequests)
  for (var q = 0; q < rawRequested.length; q++) {
    var who = clip(rawRequested[q], 100)
    if (who) requested.push(who)
    if (requested.length >= 20) break
  }
  var requestedRefs = []
  var rawRequestedRefs = toArray(raw.reviewRequestRefs)
  for (var qr = 0; qr < rawRequestedRefs.length; qr++) {
    requestedRefs.push(clip(rawRequestedRefs[qr], 120))
    if (requestedRefs.length >= 20) break
  }
  var labels = []
  var rawLabels = toArray(raw.labels)
  for (var l = 0; l < rawLabels.length; l++) {
    var label = clip(rawLabels[l], 60)
    if (label) labels.push(label)
    if (labels.length >= 20) break
  }
  var assignees = []
  var rawAssignees = toArray(raw.assignees)
  for (var a = 0; a < rawAssignees.length; a++) {
    var assignee = clip(rawAssignees[a], 100)
    if (assignee) assignees.push(assignee)
    if (assignees.length >= 10) break
  }
  var methods = []
  var rawMethods = toArray(raw.mergeMethods)
  for (var m = 0; m < rawMethods.length; m++) {
    var method = String(rawMethods[m] || "")
    if (["squash", "merge", "rebase"].indexOf(method) >= 0 && methods.indexOf(method) < 0) methods.push(method)
  }
  if (methods.length === 0) methods = ["merge"]

  var files = []
  var rawFiles = toArray(raw.files)
  for (var f = 0; f < rawFiles.length; f++) {
    var file = rawFiles[f]
    if (!file || typeof file !== "object") continue
    var path = clip(file.path, 300)
    if (!path) continue
    files.push({
      path: path,
      additions: toInt(file.additions, 0),
      deletions: toInt(file.deletions, 0),
      changeType: clip(file.changeType, 20)
    })
    if (files.length >= 50) break
  }
  var totalFiles = Math.max(toInt(raw.totalFiles, files.length), files.length)
  var filesTruncated = raw.filesTruncated === true || totalFiles > files.length

  var threads = []
  var rawThreads = toArray(raw.threads)
  for (var t = 0; t < rawThreads.length; t++) {
    var thread = rawThreads[t]
    if (!thread || typeof thread !== "object") continue
    var threadId = clip(thread.id, 200)
    var threadPath = clip(thread.path, 300)
    if (!/^[A-Za-z0-9_=+\/-]{3,200}$/.test(threadId) || !threadPath) continue
    var threadComments = []
    var rawComments = toArray(thread.comments)
    for (var tc = 0; tc < rawComments.length; tc++) {
      var comment = rawComments[tc]
      if (!comment || typeof comment !== "object") continue
      var commentAuthor = clip(comment.author, 100)
      var commentBody = clip(comment.body, 300)
      if (!commentAuthor && !commentBody) continue
      threadComments.push({
        author: commentAuthor,
        body: commentBody,
        createdAt: clip(comment.createdAt, 40)
      })
      if (threadComments.length >= 3) break
    }
    var commentsTotal = Math.max(toInt(thread.commentsTotal, threadComments.length), threadComments.length)
    var rawLine = Math.max(0, toInt(thread.line, 0))
    var originalLine = Math.max(0, toInt(thread.originalLine, 0))
    threads.push({
      id: threadId,
      path: threadPath,
      line: rawLine || originalLine,
      originalLine: originalLine,
      isResolved: thread.isResolved === true,
      isOutdated: thread.isOutdated === true,
      commentsTotal: commentsTotal,
      comments: threadComments
    })
    if (threads.length >= 50) break
  }
  threads.sort(function (a, b) {
    if (a.isResolved !== b.isResolved) return a.isResolved ? 1 : -1
    if (a.path !== b.path) return a.path < b.path ? -1 : 1
    return a.line - b.line
  })
  var computedOpen = 0
  for (var ot = 0; ot < threads.length; ot++) {
    if (!threads[ot].isResolved) computedOpen += 1
  }
  var openThreads = Math.max(0, toInt(raw.openThreads, computedOpen))
  var threadsTruncated = raw.threadsTruncated === true

  var normalizedChecks = normalChecks(checksRaw)
  normalizedChecks.total = items.length
  var rawLocal = raw.local && typeof raw.local === "object" ? raw.local : {}
  var local = {
    configured: rawLocal.configured === true,
    root: clip(rawLocal.root, 500),
    checkout: clip(rawLocal.checkout, 500),
    dirty: rawLocal.dirty === true,
    worktree: clip(rawLocal.worktree, 500),
    worktreeExists: rawLocal.worktreeExists === true
  }

  return {
    platform: cleanPlatform,
    host: cleanHost,
    repo: repo,
    number: number,
    title: clip(raw.title, 300) || repo,
    url: url,
    body: clip(raw.body, 800),
    isDraft: raw.isDraft === true,
    isPrivate: raw.isPrivate === true,
    author: clip(raw.author, 100),
    createdAt: clip(raw.createdAt, 40),
    updatedAt: clip(raw.updatedAt, 40),
    headRef: clip(raw.headRef, 200),
    baseRef: clip(raw.baseRef, 200),
    headSha: SHA_RE.test(sha) ? sha : "",
    additions: toInt(raw.additions, 0),
    deletions: toInt(raw.deletions, 0),
    changedFiles: toInt(raw.changedFiles, 0),
    mergeable: clip(raw.mergeable, 32),
    mergeStateStatus: clip(raw.mergeStateStatus, 32),
    reviewDecision: clip(raw.reviewDecision, 32),
    checks: normalizedChecks,
    checkItems: items,
    reviewers: reviewers,
    reviewDetails: reviewDetails,
    reviewRequests: requested,
    reviewRequestRefs: requestedRefs,
    comments: toInt(raw.comments, 0),
    inlineComments: toInt(raw.inlineComments, 0),
    inlineThreads: toInt(raw.inlineThreads, 0),
    inlinePartial: raw.inlinePartial === true,
    threads: threads,
    openThreads: openThreads,
    threadsTruncated: threadsTruncated,
    queued: raw.queued === true,
    queueState: clip(raw.queueState, 32),
    queuePosition: toInt(raw.queuePosition, 0),
    autoMerge: raw.autoMerge === true,
    autoMergeAt: clip(raw.autoMergeAt, 40),
    files: files,
    totalFiles: totalFiles,
    filesTruncated: filesTruncated,
    labels: labels,
    assignees: assignees,
    mergeMethods: methods,
    local: local,
    state: clip(raw.state, 32)
  }
}

function parseDetail(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return {
      ok: false,
      error: normalizedError(doc.error),
      message: clip(doc.message, 240)
    }
  }
  var detailPlatform = "github"
  var detailHost = doc.pr && typeof doc.pr === "object"
    ? (validHost(doc.pr.host) || "github.com")
    : "github.com"
  var pr = normalizeDetail(doc.pr, detailHost, detailPlatform)
  if (!pr) return { ok: false, error: "api_error", message: "" }
  return { ok: true, pr: pr }
}

function parseThreadDetail(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return { ok: false, error: normalizedError(doc.error), message: clip(doc.message, 240) }
  }
  var src = doc.thread && typeof doc.thread === "object" ? doc.thread : {}
  var id = clip(src.id, 200)
  if (!id) return { ok: false, error: "api_error", message: "" }
  var comments = []
  var rawComments = toArray(src.comments)
  for (var i = 0; i < rawComments.length && comments.length < 50; i++) {
    var comment = rawComments[i]
    if (!comment || typeof comment !== "object") continue
    comments.push({
      author: clip(comment.author, 100),
      body: clip(comment.body, 2000),
      createdAt: clip(comment.createdAt, 40)
    })
  }
  var hunk = []
  var rawHunk = toArray(src.hunk)
  for (var j = 0; j < rawHunk.length && hunk.length < 30; j++) {
    var line = rawHunk[j]
    if (!line || typeof line !== "object") continue
    var kind = String(line.kind || "ctx")
    if (["add", "del", "ctx", "hunk", "meta"].indexOf(kind) < 0) kind = "ctx"
    hunk.push({
      kind: kind,
      oldLine: toInt(line.oldLine, 0),
      newLine: toInt(line.newLine, 0),
      text: clip(line.text, 400)
    })
  }
  return {
    ok: true,
    thread: {
      id: id,
      path: clip(src.path, 300),
      line: toInt(src.line, 0),
      isResolved: src.isResolved === true,
      isOutdated: src.isOutdated === true,
      commentsTotal: Math.max(toInt(src.commentsTotal, comments.length), comments.length),
      comments: comments,
      hunk: hunk
    }
  }
}

function parseActionDetail(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "api_error", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "api_error", message: "" }
  if (doc.ok !== true) {
    return { ok: false, error: normalizedError(doc.error), message: clip(doc.message, 240) }
  }
  var src = doc.detail && typeof doc.detail === "object" ? doc.detail : {}
  var jobs = []
  var rawJobs = toArray(src.jobs)
  for (var i = 0; i < rawJobs.length && jobs.length < 60; i++) {
    var job = rawJobs[i]
    if (!job || typeof job !== "object") continue
    var id = toInt(job.id, 0)
    var name = clip(job.name, 200)
    if (!id || !name) continue
    var state = String(job.state || "")
    if (["passed", "failed", "pending", "none"].indexOf(state) < 0) state = "none"
    jobs.push({
      id: id,
      name: name,
      status: clip(job.status, 32),
      conclusion: clip(job.conclusion, 32),
      state: state,
      startedAt: clip(job.startedAt, 40),
      completedAt: clip(job.completedAt, 40),
      url: validCheckUrl(job.url, validHost(src.host) || "github.com")
    })
  }
  return {
    ok: true,
    detail: {
      platform: "github",
      host: validHost(src.host) || "github.com",
      repo: validRepo(src.repo),
      runId: toInt(src.runId, 0),
      jobs: jobs,
      total: Math.max(toInt(src.total, jobs.length), jobs.length)
    }
  }
}

function parseAction(raw) {
  var doc
  try {
    doc = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false, error: "action_failed", message: "" }
  }
  if (!doc || typeof doc !== "object") return { ok: false, error: "action_failed", message: "" }
  if (doc.ok === true) {
    var action = { ok: true, message: clip(doc.message, 240) }
    if (doc.queued === true) action.queued = true
    if (typeof doc.path === "string" && doc.path !== "") action.path = clip(doc.path, 500)
    if (typeof doc.mode === "string" && doc.mode !== "") action.mode = clip(doc.mode, 20)
    return action
  }
  return {
    ok: false,
    error: normalizedError(doc.error || "action_failed"),
    message: clip(doc.message, 240)
  }
}

function statusOf(pr) {
  var checks = pr && pr.checks ? pr.checks : {}
  var state = String(checks.state || "none")
  if (state === "failure" || pr.mergeable === "CONFLICTING" || pr.reviewDecision === "CHANGES_REQUESTED") return "failing"
  if (state === "pending") return "running"
  if (state === "success") return "passing"
  return "none"
}

function isMergeReady(pr) {
  if (!pr || pr.isDraft) return false
  var checks = pr.checks || {}
  return checks.state === "success"
    && pr.mergeable === "MERGEABLE"
    && (pr.mergeStateStatus === "CLEAN" || pr.mergeStateStatus === "HAS_HOOKS")
    && pr.reviewDecision !== "CHANGES_REQUESTED"
    && pr.reviewDecision !== "REVIEW_REQUIRED"
}

function decoratePr(pr) {
  if (!pr) return null
  var copy = {}
  for (var key in pr) copy[key] = pr[key]
  copy.id = (pr.inbox === true || pr.recent === true) && pr.id ? String(pr.id) : pr.repo + "#" + pr.number
  if (pr.inbox === true) copy.status = "inbox"
  else if (pr.recent === true) copy.status = pr.merged ? "merged" : "closed"
  else copy.status = statusOf(pr)
  copy.mergeReady = (pr.inbox === true || pr.recent === true) ? false : isMergeReady(pr)
  return copy
}

function decorateList(list) {
  var out = []
  var items = toArray(list)
  for (var i = 0; i < items.length; i++) {
    var pr = decoratePr(items[i])
    if (pr) out.push(pr)
  }
  return out
}

function ownerOf(pr) {
  var repo = String(pr && pr.repo ? pr.repo : "")
  var slash = repo.indexOf("/")
  return slash > 0 ? repo.slice(0, slash) : ""
}

function filterOptions(data) {
  var viewer = data && data.viewer ? String(data.viewer) : ""
  var seen = {}
  var owners = []
  var inbox = data && data.inbox && typeof data.inbox === "object" ? data.inbox : {}
  var lists = [
    data && data.authored ? data.authored : [],
    data && data.reviewRequests ? data.reviewRequests : [],
    data && data.issues ? data.issues : [],
    inbox.notifications ? inbox.notifications : [],
    inbox.mentions ? inbox.mentions : [],
    inbox.assigned ? inbox.assigned : [],
    data && data.recent ? data.recent : []
  ]
  for (var i = 0; i < lists.length; i++) {
    var items = toArray(lists[i])
    for (var j = 0; j < items.length; j++) {
      var owner = ownerOf(items[j])
      if (!owner || owner === viewer || seen[owner]) continue
      seen[owner] = true
      owners.push(owner)
    }
  }
  owners.sort(function(a, b) {
    var left = a.toLowerCase()
    var right = b.toLowerCase()
    if (left < right) return -1
    if (left > right) return 1
    return 0
  })
  var options = [{ key: "all", labelKey: "filter.all", isViewer: false }]
  if (viewer !== "") options.push({ key: viewer, label: "@" + viewer, isViewer: true })
  for (var k = 0; k < owners.length; k++) {
    options.push({ key: owners[k], label: owners[k], isViewer: false })
  }
  return options
}

function prMatchesQuery(pr, query) {
  var wanted = String(query || "").trim().toLowerCase()
  if (wanted === "") return true
  if (!pr) return false
  var haystack = [
    String(pr.title || ""),
    String(pr.repo || ""),
    String(pr.number || ""),
    "#" + String(pr.number || ""),
    String(pr.author || ""),
    String(pr.reason || ""),
    String(pr.type || ""),
    String(pr.kind || "")
  ].join(" ").toLowerCase()
  var tokens = wanted.split(/\s+/)
  for (var i = 0; i < tokens.length; i++) {
    var token = tokens[i]
    if (token === "") continue
    if (token.indexOf("reason:") === 0) {
      var reasonWanted = token.slice(7)
      if (String(pr.reason || "").toLowerCase().indexOf(reasonWanted) < 0) return false
      continue
    }
    if (token.indexOf("type:") === 0) {
      var typeWanted = token.slice(5)
      if (String(pr.type || "").toLowerCase().indexOf(typeWanted) < 0) return false
      continue
    }
    if (haystack.indexOf(token) < 0) return false
  }
  return true
}

function filterInbox(list, options) {
  var opts = options && typeof options === "object" ? options : {}
  var reason = String(opts.reason || "").toLowerCase()
  var type = String(opts.type || "").toLowerCase()
  var out = []
  var items = toArray(list)
  for (var i = 0; i < items.length; i++) {
    var item = items[i]
    if (!item || typeof item !== "object") continue
    if (reason !== "" && String(item.reason || "").toLowerCase() !== reason) continue
    if (type !== "" && String(item.type || "").toLowerCase() !== type) continue
    out.push(item)
  }
  return out
}

function filterByQuery(list, query) {
  var items = toArray(list)
  if (String(query || "").trim() === "") return items.slice()
  return items.filter(function(pr) { return prMatchesQuery(pr, query) })
}

function parseRuleList(value) {
  var raw = []
  if (Array.isArray(value)) raw = value
  else if (typeof value === "string") raw = value.split(/[,\n]+/)
  else return []
  var out = []
  var seen = {}
  for (var i = 0; i < raw.length; i++) {
    if (out.length >= 100) break
    if (typeof raw[i] !== "string") continue
    var text = raw[i].trim()
    if (text === "" || text.length > 140) continue
    var negated = text.charAt(0) === "!"
    if (negated) text = text.slice(1).trim()
    if (text === "" || text.indexOf("..") >= 0) continue
    var valid = false
    if (text.indexOf("/") >= 0) {
      var parts = text.split("/")
      if (parts.length === 2) {
        valid = /^[A-Za-z0-9][A-Za-z0-9-]{0,38}$/.test(parts[0]) && /^[A-Za-z0-9._-]{1,100}$/.test(parts[1])
      }
    } else {
      valid = /^[A-Za-z0-9][A-Za-z0-9-]{0,38}$/.test(text)
    }
    if (!valid) continue
    var rule = (negated ? "!" : "") + text
    var dedupe = rule.toLowerCase()
    if (seen[dedupe]) continue
    seen[dedupe] = true
    out.push(rule)
  }
  return out
}

function ruleMatchesPr(rule, pr) {
  var text = String(rule || "")
  if (text.charAt(0) === "!") text = text.slice(1)
  var lower = text.toLowerCase()
  var repo = String(pr && pr.repo ? pr.repo : "").toLowerCase()
  if (repo === "") return false
  var owner = repo.indexOf("/") >= 0 ? repo.slice(0, repo.indexOf("/")) : repo
  if (lower.indexOf("/") >= 0) return lower === repo
  return lower === owner
}

function isHiddenPr(pr, hiddenRules) {
  var rules = Array.isArray(hiddenRules) ? hiddenRules : parseRuleList(hiddenRules)
  if (rules.length === 0 || !pr) return false
  var repo = String(pr.repo || "").toLowerCase()
  var owner = ownerOf(pr).toLowerCase()
  var allowedByException = false
  var explicitHiddenRepo = false
  var hiddenByOwner = false
  for (var i = 0; i < rules.length; i++) {
    var rule = String(rules[i] || "")
    var negated = rule.charAt(0) === "!"
    var value = (negated ? rule.slice(1) : rule).toLowerCase()
    if (value.indexOf("/") >= 0) {
      if (value === repo) {
        if (negated) allowedByException = true
        else explicitHiddenRepo = true
      }
    } else if (value === owner) {
      if (negated) allowedByException = true
      else hiddenByOwner = true
    }
  }
  if (explicitHiddenRepo) return true
  if (!hiddenByOwner) return false
  return !allowedByException
}

function isInFocus(pr, focusMode, focusRules) {
  if (focusMode !== true) return true
  var rules = Array.isArray(focusRules) ? focusRules : parseRuleList(focusRules)
  if (rules.length === 0 || !pr) return true
  var hasPositive = false
  var positiveMatch = false
  for (var i = 0; i < rules.length; i++) {
    var rule = String(rules[i] || "")
    var negated = rule.charAt(0) === "!"
    var matches = ruleMatchesPr(rule, pr)
    if (negated) {
      if (matches) return false
    } else {
      hasPositive = true
      if (matches) positiveMatch = true
    }
  }
  if (!hasPositive) return true
  return positiveMatch
}

function isPrVisible(pr, options) {
  var opts = options && typeof options === "object" ? options : {}
  if (isHiddenPr(pr, opts.hidden)) return false
  if (!isInFocus(pr, opts.focusMode === true, opts.focusOwners)) return false
  return true
}

function filterVisible(list, options) {
  var items = toArray(list)
  return items.filter(function(pr) { return isPrVisible(pr, options) })
}

function filterByOwner(list, owner) {
  var items = decorateList(list)
  if (!owner || owner === "all") return items
  var wanted = String(owner)
  var out = []
  for (var i = 0; i < items.length; i++) {
    if (ownerOf(items[i]) === wanted) out.push(items[i])
  }
  return out
}

function statusRank(pr) {
  if (pr.status === "failing") return 0
  if (pr.status === "running") return 1
  if (pr.status === "passing") return 2
  return 3
}

function updatedMs(pr) {
  var parsed = Date.parse(String(pr.updatedAt || ""))
  return isFinite(parsed) ? parsed : 0
}

function sortPrs(list, mode) {
  var arr = decorateList(list)
  var sortMode = String(mode || "status")
  arr.sort(function(a, b) {
    if (sortMode === "updated") {
      return updatedMs(b) - updatedMs(a)
    }
    if (sortMode === "age") {
      return updatedMs(a) - updatedMs(b)
    }
    if (sortMode === "clock") {
      var clockA = Date.parse(String(a.createdAt || ""))
      var clockB = Date.parse(String(b.createdAt || ""))
      if (!isFinite(clockA)) clockA = updatedMs(a)
      if (!isFinite(clockB)) clockB = updatedMs(b)
      if (clockA !== clockB) return clockA - clockB
      return updatedMs(a) - updatedMs(b)
    }
    if (sortMode === "date") {
      var createdA = Date.parse(String(a.createdAt || ""))
      var createdB = Date.parse(String(b.createdAt || ""))
      if (!isFinite(createdA)) createdA = 0
      if (!isFinite(createdB)) createdB = 0
      if (createdA !== createdB) return createdB - createdA
      return updatedMs(b) - updatedMs(a)
    }
    var draftDelta = (a.isDraft ? 1 : 0) - (b.isDraft ? 1 : 0)
    if (draftDelta !== 0) return draftDelta
    var rankDelta = statusRank(a) - statusRank(b)
    if (rankDelta !== 0) return rankDelta
    return updatedMs(b) - updatedMs(a)
  })
  return arr
}

function summary(data, opts) {
  var options = opts && typeof opts === "object" ? opts : {}
  var countDrafts = options.countDrafts === true
  var authored = decorateList(data ? data.authored : [])
  var reviews = decorateList(data ? data.reviewRequests : [])
  if (!countDrafts) {
    authored = authored.filter(function(pr) { return !pr.isDraft })
    reviews = reviews.filter(function(pr) { return !pr.isDraft })
  }
  var failing = 0
  var running = 0
  var ready = 0
  for (var i = 0; i < authored.length; i++) {
    if (authored[i].status === "failing") failing++
    if (authored[i].status === "running") running++
    if (authored[i].mergeReady) ready++
  }
  var authoredCount = authored.length
  var reviewCount = reviews.length
  var inbox = data && data.inbox && typeof data.inbox === "object" ? data.inbox : {}
  var notificationsCount = toArray(inbox.notifications).length
  var mentionsCount = toArray(inbox.mentions).length
  var assignedCount = toArray(inbox.assigned).length
  var badge = String(options.badge || "attention")
  var count = 0
  var active = failing > 0 || reviewCount > 0 || notificationsCount > 0
  if (badge === "attention") count = failing + reviewCount + notificationsCount
  else if (badge === "failing") count = failing
  else if (badge === "authored") count = authoredCount
  else {
    count = 0
    active = false
  }
  return {
    count: count,
    active: active,
    failing: failing,
    running: running,
    ready: ready,
    authoredCount: authoredCount,
    reviewCount: reviewCount,
    notificationsCount: notificationsCount,
    mentionsCount: mentionsCount,
    assignedCount: assignedCount,
    inboxCount: notificationsCount + mentionsCount + assignedCount,
    total: authoredCount + reviewCount
  }
}

function groupValueOf(pr, groupBy) {
  if (groupBy === "repo") return String(pr.repo || "")
  if (groupBy === "owner") return ownerOf(pr)
  return ""
}

function groupedItems(list, groupBy) {
  var items = toArray(list).slice()
  if (groupBy !== "owner" && groupBy !== "repo") return [{ key: "", items: items }]
  var indexed = items.map(function(pr, index) {
    return { pr: pr, index: index, group: groupValueOf(pr, groupBy) }
  })
  indexed.sort(function(a, b) {
    var left = a.group.toLowerCase()
    var right = b.group.toLowerCase()
    if (left < right) return -1
    if (left > right) return 1
    return a.index - b.index
  })
  var groups = []
  var current = null
  for (var i = 0; i < indexed.length; i++) {
    var entry = indexed[i]
    if (!current || current.key !== entry.group) {
      current = { key: entry.group, items: [] }
      groups.push(current)
    }
    current.items.push(entry.pr)
  }
  return groups
}

function appendSectionRows(rows, sectionKey, titleKey, list, groupBy, collapsedGroups) {
  var items = toArray(list)
  if (items.length === 0) return
  rows.push({ type: "section", key: sectionKey, titleKey: titleKey, count: items.length })
  var effectiveGroup = sectionKey === "issues" ? "owner" : groupBy
  var normalizedGroup = effectiveGroup === "owner" || effectiveGroup === "repo" ? effectiveGroup : "none"
  if (normalizedGroup === "none") {
    for (var i = 0; i < items.length; i++) {
      rows.push({ type: "pr", key: items[i].id, section: sectionKey, pr: items[i] })
    }
    return
  }
  var groups = groupedItems(items, normalizedGroup)
  var collapsed = toArray(collapsedGroups)
  for (var g = 0; g < groups.length; g++) {
    var group = groups[g]
    var groupKey = sectionKey + ":" + normalizedGroup + ":" + group.key
    var collapsible = sectionKey === "issues"
    var isCollapsed = collapsible && collapsed.indexOf(groupKey) >= 0
    rows.push({
      type: "group",
      key: groupKey,
      section: sectionKey,
      group: group.key,
      label: group.key,
      count: group.items.length,
      collapsible: collapsible,
      collapsed: isCollapsed
    })
    if (isCollapsed) continue
    for (var j = 0; j < group.items.length; j++) {
      rows.push({
        type: "pr",
        key: group.items[j].id,
        section: sectionKey,
        group: group.key,
        pr: group.items[j]
      })
    }
  }
}

function resolveNowMs(value) {
  if (typeof value === "number" && isFinite(value)) return value
  var parsed = Date.parse(String(value || ""))
  return isFinite(parsed) ? parsed : Date.now()
}

function recentTimestamp(pr) {
  if (!pr || typeof pr !== "object") return 0
  var stamps = [
    Date.parse(String(pr.mergedAt || "")),
    Date.parse(String(pr.closedAt || "")),
    Date.parse(String(pr.updatedAt || ""))
  ]
  var best = 0
  for (var i = 0; i < stamps.length; i++) {
    if (isFinite(stamps[i]) && stamps[i] > best) best = stamps[i]
  }
  return best
}

function clampRecentOptions(options) {
  var opts = options && typeof options === "object" ? options : {}
  var nowMs = resolveNowMs(opts.now)
  var windowHours = opts.windowHours === undefined
    ? RECENT_WINDOW_HOURS
    : Math.max(1, Math.min(720, Number(opts.windowHours) || RECENT_WINDOW_HOURS))
  var maxItems = opts.maxItems === undefined
    ? RECENT_MAX_ITEMS
    : Math.max(0, Math.min(50, Math.floor(Number(opts.maxItems) || 0)))
  return { nowMs: nowMs, windowHours: windowHours, maxItems: maxItems }
}

function filterRecent(list, options) {
  var opts = clampRecentOptions(options)
  var cutoff = opts.nowMs - opts.windowHours * 3600000
  var futureSkew = opts.nowMs + 300000
  var decorated = decorateList(list)
  var out = []
  for (var i = 0; i < decorated.length; i++) {
    var ts = recentTimestamp(decorated[i])
    if (ts < cutoff || ts > futureSkew) continue
    var item = {}
    for (var key in decorated[i]) item[key] = decorated[i][key]
    item.recentAt = new Date(ts).toISOString()
    item.recentTs = ts
    out.push(item)
  }
  out.sort(function (a, b) {
    if (b.recentTs !== a.recentTs) return b.recentTs - a.recentTs
    return a.id < b.id ? -1 : (a.id > b.id ? 1 : 0)
  })
  return out.slice(0, opts.maxItems)
}

function localDayStart(nowMs, offsetMinutes) {
  var dayMs = 86400000
  var offset = Number(offsetMinutes) || 0
  var shifted = nowMs + offset * 60000
  var startShifted = Math.floor(shifted / dayMs) * dayMs
  return startShifted - offset * 60000
}

function recentSummary(list, options) {
  var opts = clampRecentOptions(options)
  var offset = options && options.timezoneOffsetMinutes !== undefined
    ? Number(options.timezoneOffsetMinutes) || 0
    : -new Date(opts.nowMs).getTimezoneOffset()
  var dayStart = localDayStart(opts.nowMs, offset)
  var dayEnd = dayStart + 86400000
  var windowItems = filterRecent(list, {
    now: opts.nowMs,
    windowHours: opts.windowHours,
    maxItems: 50
  })
  var merged = 0
  var closed = 0
  var todayMerged = 0
  var todayClosed = 0
  for (var i = 0; i < windowItems.length; i++) {
    var item = windowItems[i]
    var isMerged = item.merged === true
    if (isMerged) merged += 1
    else closed += 1
    var ts = recentTimestamp(item)
    if (ts >= dayStart && ts < dayEnd && ts <= opts.nowMs + 300000) {
      if (isMerged) todayMerged += 1
      else todayClosed += 1
    }
  }
  return {
    merged: merged,
    closed: closed,
    windowTotal: merged + closed,
    todayMerged: todayMerged,
    todayClosed: todayClosed,
    todayTotal: todayMerged + todayClosed,
    dayStart: new Date(dayStart).toISOString(),
    timezoneOffsetMinutes: offset
  }
}

function docketInfo(pr, waitingOn, options) {
  var opts = options && typeof options === "object" ? options : {}
  var nowMs = resolveNowMs(opts.now)
  var dueHours = opts.dueHours === undefined
    ? DOCKET_DEFAULT_DUE_HOURS
    : Math.max(1, Math.min(720, Number(opts.dueHours) || DOCKET_DEFAULT_DUE_HOURS))
  var mode = waitingOn === "others" ? "others" : "me"
  var created = Date.parse(String(pr && pr.createdAt ? pr.createdAt : ""))
  if (!isFinite(created)) created = Date.parse(String(pr && pr.updatedAt ? pr.updatedAt : ""))
  if (!isFinite(created)) created = nowMs
  var ageMs = Math.max(0, nowMs - created)
  var ageHours = ageMs / 3600000
  return {
    waitingOn: mode,
    ageMs: ageMs,
    ageHours: ageHours,
    dueHours: dueHours,
    overdue: mode === "me" && ageHours >= dueHours
  }
}

function docketOverdueCount(list, options) {
  var items = toArray(list)
  var count = 0
  for (var i = 0; i < items.length; i++) {
    if (docketInfo(items[i], "me", options).overdue) count += 1
  }
  return count
}

function buildRows(authored, reviews, options) {
  var opts = options && typeof options === "object" ? options : {}
  var groupBy = String(opts.groupBy || "none")
  var inbox = opts.inbox && typeof opts.inbox === "object" ? opts.inbox : {}
  var rows = []
  var collapsedGroups = toArray(opts.collapsedGroups)
  appendSectionRows(rows, "review", "section.review", reviews, groupBy)
  appendSectionRows(rows, "mine", "section.mine", authored, groupBy)
  appendSectionRows(rows, "issues", "section.issues", opts.issues, "owner", collapsedGroups)
  appendSectionRows(rows, "recent", "section.recent", opts.recent, groupBy)
  appendSectionRows(rows, "notifications", "section.notifications", inbox.notifications, groupBy)
  appendSectionRows(rows, "mentions", "section.mentions", inbox.mentions, groupBy)
  appendSectionRows(rows, "assigned", "section.assigned", inbox.assigned, groupBy)
  var extras = opts.extras && typeof opts.extras === "object" ? opts.extras : {}
  appendSectionRows(rows, "actions", "section.actions", extras.actions, groupBy)
  appendSectionRows(rows, "alerts", "section.alerts", extras.alerts, groupBy)
  return rows
}

function navIds(rows) {
  var ids = []
  var list = toArray(rows)
  for (var i = 0; i < list.length; i++) {
    var row = list[i]
    if (!row) continue
    if (row.type === "pr" || (row.type === "group" && row.collapsible === true)) ids.push(row.key)
  }
  return ids
}

function nextId(rows, currentId, direction) {
  var ids = navIds(rows)
  if (ids.length === 0) return ""
  var dir = direction < 0 ? -1 : 1
  var index = ids.indexOf(String(currentId || ""))
  if (index < 0) return dir < 0 ? ids[ids.length - 1] : ids[0]
  var next = index + dir
  if (next < 0) next = 0
  if (next >= ids.length) next = ids.length - 1
  return ids[next]
}

function rowIndex(rows, key) {
  if (!key) return -1
  var list = toArray(rows)
  for (var i = 0; i < list.length; i++) {
    if (list[i] && list[i].key === key && (list[i].type === "pr" || list[i].type === "group")) return i
  }
  return -1
}

function findPr(rows, key) {
  var list = toArray(rows)
  for (var i = 0; i < list.length; i++) {
    if (list[i] && list[i].type === "pr" && list[i].key === key) return list[i].pr
  }
  return null
}

function reviewKey(decision) {
  var value = String(decision || "")
  if (value === "APPROVED") return "approved"
  if (value === "CHANGES_REQUESTED") return "changes"
  if (value === "REVIEW_REQUIRED") return "required"
  return ""
}

function mergeBlockReason(pr) {
  if (!pr) return "unknown"
  if (pr.isDraft) return "draft"
  if (pr.mergeable === "CONFLICTING") return "conflicts"
  if (pr.mergeable === "UNKNOWN" || !pr.mergeable) return "unknown"
  var checks = pr.checks || {}
  if (checks.state === "failure") return "checks_failing"
  if (checks.state === "pending") return "checks_running"
  if (pr.reviewDecision === "CHANGES_REQUESTED") return "changes_requested"
  if (pr.reviewDecision === "REVIEW_REQUIRED") return "review_required"
  if (pr.mergeStateStatus === "DIRTY") return "conflicts"
  if (pr.mergeStateStatus === "BEHIND") return "behind"
  if (pr.mergeStateStatus === "BLOCKED") return "blocked"
  if (pr.mergeStateStatus === "UNSTABLE") return "checks_failing"
  if (pr.mergeStateStatus && pr.mergeStateStatus !== "CLEAN" && pr.mergeStateStatus !== "HAS_HOOKS") return "blocked"
  if (pr.mergeable !== "MERGEABLE") return "not_mergeable"
  return ""
}

function ageParts(iso, nowMs) {
  var then = Date.parse(String(iso || ""))
  if (!isFinite(then)) return { n: 0, unit: "now" }
  var now = typeof nowMs === "number" ? nowMs : Date.now()
  var seconds = Math.max(0, Math.floor((now - then) / 1000))
  if (seconds < 60) return { n: 0, unit: "now" }
  var minutes = Math.floor(seconds / 60)
  if (minutes < 60) return { n: minutes, unit: "m" }
  var hours = Math.floor(minutes / 60)
  if (hours < 24) return { n: hours, unit: "h" }
  var days = Math.floor(hours / 24)
  if (days < 14) return { n: days, unit: "d" }
  return { n: Math.floor(days / 7), unit: "w" }
}

function allowedEvents(events, opts) {
  var options = opts && typeof opts === "object" ? opts : {}
  var out = []
  var list = toArray(events)
  for (var i = 0; i < list.length; i++) {
    var ev = list[i]
    if (!ev) continue
    if (ev.kind === "review_request" && options.notifyReviewRequests === false) continue
    if (ev.kind === "ci_failed" && options.notifyFailures === false) continue
    if (ev.kind === "ready" && options.notifyReady === false) continue
    out.push(ev)
  }
  return out
}

function eventCounts(events) {
  var counts = { review_request: 0, ci_failed: 0, ready: 0 }
  var list = toArray(events)
  for (var i = 0; i < list.length; i++) {
    if (list[i] && counts[list[i].kind] !== undefined) counts[list[i].kind]++
  }
  return counts
}

function detailReviewGroups(detail) {
  var approved = []
  var changes = []
  var requested = []
  var other = []
  var reviews = detail && Array.isArray(detail.reviewers) ? detail.reviewers : []
  for (var i = 0; i < reviews.length; i++) {
    var item = reviews[i]
    if (item.state === "APPROVED") approved.push(item.login)
    else if (item.state === "CHANGES_REQUESTED") changes.push(item.login)
    else other.push(item.login)
  }
  var pending = detail && Array.isArray(detail.reviewRequests) ? detail.reviewRequests : []
  for (var j = 0; j < pending.length; j++) requested.push(pending[j])
  return { approved: approved, changes: changes, requested: requested, other: other }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parseList: parseList,
    parseExtras: parseExtras,
    parseFileDiff: parseFileDiff,
    parseIssue: parseIssue,
    normalizeIssue: normalizeIssue,
    parseDetail: parseDetail,
    parseAction: parseAction,
    parseActionDetail: parseActionDetail,
    parseThreadDetail: parseThreadDetail,
    normalizeDetail: normalizeDetail,
    decoratePr: decoratePr,
    decorateList: decorateList,
    ownerOf: ownerOf,
    filterOptions: filterOptions,
    filterByOwner: filterByOwner,
    prMatchesQuery: prMatchesQuery,
    filterByQuery: filterByQuery,
    filterInbox: filterInbox,
    parseRuleList: parseRuleList,
    ruleMatchesPr: ruleMatchesPr,
    isHiddenPr: isHiddenPr,
    isInFocus: isInFocus,
    isPrVisible: isPrVisible,
    filterVisible: filterVisible,
    sortPrs: sortPrs,
    summary: summary,
    buildRows: buildRows,
    navIds: navIds,
    nextId: nextId,
    rowIndex: rowIndex,
    findPr: findPr,
    statusOf: statusOf,
    isMergeReady: isMergeReady,
    reviewKey: reviewKey,
    mergeBlockReason: mergeBlockReason,
    ageParts: ageParts,
    allowedEvents: allowedEvents,
    eventCounts: eventCounts,
    detailReviewGroups: detailReviewGroups,
    validRepo: validRepo,
    validHost: validHost,
    validUrl: validUrl,
    validItemUrl: validItemUrl,
    normalizeInbox: normalizeInbox,
    normalizeRecentList: normalizeRecentList,
    recentTimestamp: recentTimestamp,
    filterRecent: filterRecent,
    recentSummary: recentSummary,
    localDayStart: localDayStart,
    docketInfo: docketInfo,
    docketOverdueCount: docketOverdueCount,
    DOCKET_DEFAULT_DUE_HOURS: DOCKET_DEFAULT_DUE_HOURS,
    RECENT_WINDOW_HOURS: RECENT_WINDOW_HOURS,
    RECENT_MAX_ITEMS: RECENT_MAX_ITEMS
  }
}
