const assert = require("node:assert/strict")
const test = require("node:test")
const M = require("../Model.js")

function pr(overrides) {
  return Object.assign({
    repo: "acme/app",
    number: 1,
    title: "Example PR",
    url: "https://github.com/acme/app/pull/1",
    isDraft: false,
    isPrivate: false,
    author: "alice",
    reviewDecision: "",
    mergeable: "MERGEABLE",
    mergeStateStatus: "CLEAN",
    headRef: "feature",
    baseRef: "main",
    headSha: "a".repeat(40),
    createdAt: "2026-12-20T10:00:00Z",
    updatedAt: "2026-12-29T10:00:00Z",
    checks: { state: "success", total: 2, passed: 2, failed: 0, pending: 0 }
  }, overrides || {})
}

test("parseList validates JSON and drops malformed rows", () => {
  const bad = M.parseList("not json")
  assert.equal(bad.ok, false)
  assert.equal(bad.error, "api_error")

  const refused = M.parseList(JSON.stringify({ ok: false, error: "not_authenticated", message: "run gh auth login" }))
  assert.deepEqual(refused, {
    ok: false,
    error: "not_authenticated",
    message: "run gh auth login",
    retryAt: "",
    retrySeconds: 0
  })

  const limited = M.parseList(JSON.stringify({
    ok: false,
    error: "rate_limited",
    message: "API rate limit exceeded",
    retryAt: "2026-12-30T22:00:00Z",
    retrySeconds: 999999
  }))
  assert.equal(limited.error, "rate_limited")
  assert.equal(limited.retryAt, "2026-12-30T22:00:00Z")
  assert.equal(limited.retrySeconds, 86400)

  const result = M.parseList(JSON.stringify({
    ok: true,
    viewer: "alice",
    authored: [
      pr(),
      pr({ repo: "acme/app;rm -rf /", number: 2 }),
      pr({ url: "javascript:alert(1)", number: 3 }),
      pr({ number: 4, title: "<img src=x onerror=alert(1)>", updatedAt: "2026-12-29T11:00:00Z" })
    ],
    reviewRequests: [],
    events: [{ kind: "review_request", repo: "acme/app", number: 5, title: "x", private: false, url: "https://github.com/acme/app/pull/5" }],
    stale: true,
    partial: false,
    warning: "rate_limited",
    retryAt: "2026-12-30T22:00:00Z",
    retrySeconds: 120,
    rateLimit: { limit: 5000, remaining: 4321, resetAt: "2026-12-30T22:00:00Z", cost: 2, resource: "graphql" },
    queryWarning: "invalid_query"
  }))
  assert.equal(result.ok, true)
  assert.equal(result.data.viewer, "alice")
  assert.deepEqual(result.data.authored.map(item => item.number), [1, 4])
  assert.equal(result.data.authored[1].title, "<img src=x onerror=alert(1)>")
  assert.equal(result.data.events.length, 1)
  assert.equal(result.data.stale, true)
  assert.equal(result.data.partial, false)
  assert.equal(result.data.warning, "rate_limited")
  assert.equal(result.data.retrySeconds, 120)
  assert.equal(result.data.rateLimit.remaining, 4321)
  assert.equal(result.data.rateLimit.cost, 2)
  assert.equal(result.data.rateLimit.resource, "graphql")
  assert.equal(result.data.queryWarning, "invalid_query")

  const weird = M.parseList(JSON.stringify({
    ok: true,
    stale: false,
    warning: "not_real",
    retrySeconds: -5,
    rateLimit: { limit: "x", remaining: 10, resetAt: 123 }
  }))
  assert.equal(weird.data.warning, "api_error")
  assert.equal(weird.data.retrySeconds, 0)
  assert.equal(weird.data.rateLimit.limit, 0)
  assert.equal(weird.data.rateLimit.resetAt, "123")
  assert.equal(weird.data.queryWarning, "")
  const noLimit = M.parseList(JSON.stringify({ ok: true, rateLimit: {} }))
  assert.equal(noLimit.data.rateLimit, null)
  const clean = M.parseList(JSON.stringify({ ok: true, queryWarning: "other" }))
  assert.equal(clean.data.queryWarning, "")
})

test("summary follows the configured badge and draft setting", () => {
  const data = {
    authored: [
      pr({ number: 1, checks: { state: "failure", failed: 1, passed: 1, pending: 0, total: 2 } }),
      pr({ number: 2, checks: { state: "pending", failed: 0, passed: 1, pending: 1, total: 2 } }),
      pr({ number: 3, checks: { state: "success" } }),
      pr({ number: 4, isDraft: true })
    ],
    reviewRequests: [pr({ number: 5 }), pr({ number: 6, isDraft: true })]
  }
  const attention = M.summary(data, { badge: "attention", countDrafts: false })
  assert.equal(attention.authoredCount, 3)
  assert.equal(attention.reviewCount, 1)
  assert.equal(attention.failing, 1)
  assert.equal(attention.running, 1)
  assert.equal(attention.count, 2)
  assert.equal(attention.active, true)

  const failing = M.summary(data, { badge: "failing", countDrafts: false })
  assert.equal(failing.count, 1)

  const authored = M.summary(data, { badge: "authored", countDrafts: true })
  assert.equal(authored.authoredCount, 4)
  assert.equal(authored.reviewCount, 2)
  assert.equal(authored.count, 4)

  const none = M.summary(data, { badge: "none" })
  assert.equal(none.count, 0)
  assert.equal(none.active, false)
})

test("sortPrs orders by status, date, recently updated and oldest", () => {
  const list = [
    pr({ number: 1, checks: { state: "none" }, updatedAt: "2026-12-29T12:00:00Z", createdAt: "2026-12-01T10:00:00Z" }),
    pr({ number: 2, checks: { state: "pending" }, updatedAt: "2026-12-29T09:00:00Z", createdAt: "2026-12-05T10:00:00Z" }),
    pr({ number: 3, checks: { state: "failure" }, updatedAt: "2026-12-28T09:00:00Z", createdAt: "2026-12-03T10:00:00Z" }),
    pr({ number: 4, checks: { state: "success" }, updatedAt: "2026-12-29T13:00:00Z", createdAt: "2026-12-02T10:00:00Z" }),
    pr({ number: 5, isDraft: true, checks: { state: "success" }, updatedAt: "2026-12-29T14:00:00Z", createdAt: "2026-12-04T10:00:00Z" })
  ]
  assert.deepEqual(M.sortPrs(list, "status").map(item => item.number), [3, 2, 4, 1, 5])
  assert.deepEqual(M.sortPrs(list, "updated").map(item => item.number), [5, 4, 1, 2, 3])
  assert.deepEqual(M.sortPrs(list, "age").map(item => item.number), [3, 2, 1, 4, 5])
  assert.deepEqual(M.sortPrs(list, "date").map(item => item.number), [2, 5, 3, 4, 1])
  assert.deepEqual(M.sortPrs(list, "clock").map(item => item.number), [1, 4, 3, 5, 2])
  assert.equal(M.sortPrs(list, "status")[0].status, "failing")
})

test("buildRows puts review requests first and navigation stays inside PR rows", () => {
  const reviews = [M.decoratePr(pr({ number: 10 }))]
  const authored = [M.decoratePr(pr({ number: 1 })), M.decoratePr(pr({ number: 2 }))]
  const rows = M.buildRows(authored, reviews)
  assert.deepEqual(rows.map(row => row.type), ["section", "pr", "section", "pr", "pr"])
  assert.deepEqual(M.navIds(rows), ["acme/app#10", "acme/app#1", "acme/app#2"])
  assert.equal(M.nextId(rows, "", 1), "acme/app#10")
  assert.equal(M.nextId(rows, "acme/app#10", 1), "acme/app#1")
  assert.equal(M.nextId(rows, "acme/app#2", 1), "acme/app#2")
  assert.equal(M.nextId(rows, "acme/app#1", -1), "acme/app#10")
  assert.equal(M.nextId(rows, "unknown", -1), "acme/app#2")
  assert.equal(M.rowIndex(rows, "acme/app#2"), 4)
  assert.equal(M.findPr(rows, "acme/app#1").number, 1)
  assert.deepEqual(M.buildRows([], []), [])
})

test("mergeBlockReason reports every blocking state", () => {
  assert.equal(M.mergeBlockReason(pr()), "")
  assert.equal(M.mergeBlockReason(pr({ isDraft: true })), "draft")
  assert.equal(M.mergeBlockReason(pr({ mergeable: "CONFLICTING" })), "conflicts")
  assert.equal(M.mergeBlockReason(pr({ mergeable: "UNKNOWN" })), "unknown")
  assert.equal(M.mergeBlockReason(pr({ checks: { state: "failure" } })), "checks_failing")
  assert.equal(M.mergeBlockReason(pr({ checks: { state: "pending" } })), "checks_running")
  assert.equal(M.mergeBlockReason(pr({ reviewDecision: "CHANGES_REQUESTED" })), "changes_requested")
  assert.equal(M.mergeBlockReason(pr({ reviewDecision: "REVIEW_REQUIRED" })), "review_required")
  assert.equal(M.mergeBlockReason(pr({ mergeStateStatus: "DIRTY" })), "conflicts")
  assert.equal(M.mergeBlockReason(pr({ mergeStateStatus: "BEHIND" })), "behind")
  assert.equal(M.mergeBlockReason(pr({ mergeStateStatus: "BLOCKED" })), "blocked")
  assert.equal(M.mergeBlockReason(pr({ mergeStateStatus: "UNSTABLE" })), "checks_failing")
  assert.equal(M.mergeBlockReason(pr({ mergeStateStatus: "UNKNOWN" })), "blocked")
  assert.equal(M.mergeBlockReason(null), "unknown")
})

test("isMergeReady does not treat no checks or unknown merge state as ready", () => {
  assert.equal(M.isMergeReady(pr()), true)
  assert.equal(M.isMergeReady(pr({ checks: { state: "none" } })), false)
  assert.equal(M.isMergeReady(pr({ reviewDecision: "REVIEW_REQUIRED" })), false)
  assert.equal(M.isMergeReady(pr({ isDraft: true })), false)
  assert.equal(M.isMergeReady(pr({ mergeStateStatus: "UNKNOWN" })), false)
})

test("ageParts returns compact localized units", () => {
  const now = Date.parse("2026-12-29T12:00:00Z")
  assert.deepEqual(M.ageParts("2026-12-29T11:59:30Z", now), { n: 0, unit: "now" })
  assert.deepEqual(M.ageParts("2026-12-29T11:40:00Z", now), { n: 20, unit: "m" })
  assert.deepEqual(M.ageParts("2026-12-29T07:00:00Z", now), { n: 5, unit: "h" })
  assert.deepEqual(M.ageParts("2026-12-26T12:00:00Z", now), { n: 3, unit: "d" })
  assert.deepEqual(M.ageParts("2026-12-10T12:00:00Z", now), { n: 2, unit: "w" })
})

test("parseDetail validates, clips and normalizes the detail payload", () => {
  const detail = {
    ok: true,
    pr: {
      repo: "acme/app",
      number: 7,
      title: "Detail",
      url: "https://github.com/acme/app/pull/7",
      body: "hello",
      author: "alice",
      mergeStateStatus: "CLEAN",
      mergeMethods: ["squash", "nope", "squash", "rebase"],
      checks: { state: "failure", passed: 1, failed: 1, pending: 0, items: [
        { name: "lint", state: "failed", raw: "FAILURE", url: "javascript:alert(1)" },
        { name: "skip", state: "weird" },
        { name: "test", state: "passed", raw: "SUCCESS", url: "https://github.com/acme/app/runs/1" }
      ] },
      reviewers: [{ login: "bob", state: "APPROVED" }],
      reviewRequests: ["carol", "team:Core"],
      reviewRequestRefs: ["carol", "acme/core"],
      labels: ["bug"],
      assignees: ["alice", "bob"],
      comments: 2,
      inlineComments: 4,
      inlineThreads: 3,
      inlinePartial: true,
      threads: [
        {
          id: "PRRT_resolved", path: "src/b.ts", line: 0, originalLine: 3,
          isResolved: true, isOutdated: true, commentsTotal: 1,
          comments: [{ author: "dave", body: "Typo", createdAt: "2026-12-29T09:00:00Z" }]
        },
        {
          id: "PRRT_open", path: "src/a.ts", line: 12, originalLine: 10,
          isResolved: false, isOutdated: false, commentsTotal: 5,
          comments: [{ author: "bob", body: "Fix this", createdAt: "2026-12-29T10:00:00Z" }]
        }
      ],
      openThreads: 1,
      threadsTruncated: true,
      reviewDecision: "REVIEW_REQUIRED",
      local: {
        configured: true, root: "/home/u/Projects", checkout: "/home/u/Projects/app",
        dirty: true, worktree: "/home/u/Projects/app-pr-7", worktreeExists: true
      },
      queued: true,
      queueState: "AWAITING_CHECKS",
      queuePosition: 2,
      autoMerge: true,
      autoMergeAt: "2026-12-30T20:00:00Z",
      files: [
        { path: "src/a.ts", additions: 5, deletions: 1, changeType: "MODIFIED" },
        { path: "", additions: 99, deletions: 99, changeType: "ADDED" },
        "bad"
      ],
      totalFiles: 9,
      filesTruncated: true,
      additions: 5,
      deletions: 1,
      changedFiles: 2
    }
  }
  const parsed = M.parseDetail(JSON.stringify(detail))
  assert.equal(parsed.ok, true)
  assert.deepEqual(parsed.pr.mergeMethods, ["squash", "rebase"])
  assert.deepEqual(parsed.pr.checkItems.map(item => item.name), ["lint", "test"])
  assert.equal(parsed.pr.checkItems[0].url, "")
  assert.equal(parsed.pr.checkItems[1].url, "https://github.com/acme/app/runs/1")
  assert.deepEqual(parsed.pr.files, [{ path: "src/a.ts", additions: 5, deletions: 1, changeType: "MODIFIED" }])
  assert.equal(parsed.pr.totalFiles, 9)
  assert.equal(parsed.pr.filesTruncated, true)
  assert.equal(parsed.pr.comments, 2)
  assert.equal(parsed.pr.inlineComments, 4)
  assert.equal(parsed.pr.inlineThreads, 3)
  assert.equal(parsed.pr.inlinePartial, true)
  assert.equal(parsed.pr.queued, true)
  assert.equal(parsed.pr.queueState, "AWAITING_CHECKS")
  assert.equal(parsed.pr.queuePosition, 2)
  assert.equal(parsed.pr.autoMerge, true)
  assert.equal(parsed.pr.autoMergeAt, "2026-12-30T20:00:00Z")
  assert.equal(parsed.pr.openThreads, 1)
  assert.equal(parsed.pr.threadsTruncated, true)
  assert.equal(parsed.pr.threads.length, 2)
  assert.equal(parsed.pr.threads[0].id, "PRRT_open")
  assert.equal(parsed.pr.threads[0].line, 12)
  assert.equal(parsed.pr.threads[0].originalLine, 10)
  assert.equal(parsed.pr.threads[0].comments[0].author, "bob")
  assert.equal(parsed.pr.threads[1].id, "PRRT_resolved")
  assert.equal(parsed.pr.threads[1].line, 3)
  assert.equal(parsed.pr.threads[1].isOutdated, true)
  assert.deepEqual(parsed.pr.assignees, ["alice", "bob"])
  assert.deepEqual(parsed.pr.reviewRequestRefs, ["carol", "acme/core"])
  assert.deepEqual(parsed.pr.local, {
    configured: true,
    root: "/home/u/Projects",
    checkout: "/home/u/Projects/app",
    dirty: true,
    worktree: "/home/u/Projects/app-pr-7",
    worktreeExists: true
  })
  assert.deepEqual(parsed.pr.labels, ["bug"])

  const manyFiles = {
    ok: true,
    pr: {
      repo: "acme/app", number: 8, title: "Many files", url: "https://github.com/acme/app/pull/8",
      files: Array.from({ length: 60 }, (_, index) => ({
        path: `file-${index}.txt`, additions: 1, deletions: 0, changeType: "ADDED"
      })),
      totalFiles: 60,
      filesTruncated: false
    }
  }
  const capped = M.parseDetail(JSON.stringify(manyFiles))
  assert.equal(capped.pr.files.length, 50)
  assert.equal(capped.pr.totalFiles, 60)
  assert.equal(capped.pr.filesTruncated, true)
  const groups = M.detailReviewGroups(parsed.pr)
  assert.deepEqual(groups.approved, ["bob"])
  assert.deepEqual(groups.requested, ["carol", "team:Core"])
  assert.equal(M.parseDetail("{oops").ok, false)
  assert.equal(M.parseDetail(JSON.stringify({ ok: false, error: "rate_limited" })).error, "rate_limited")
})

test("normalizeDetail caps labels, assignees and reviewer refs", () => {
  const detail = {
    repo: "acme/app",
    number: 9,
    title: "Meta",
    url: "https://github.com/acme/app/pull/9",
    labels: Array.from({ length: 25 }, (_, i) => `label-${i}`),
    assignees: Array.from({ length: 15 }, (_, i) => `user-${i}`),
    reviewRequests: Array.from({ length: 25 }, (_, i) => `user-${i}`),
    reviewRequestRefs: Array.from({ length: 25 }, (_, i) => `org/team-${i}`)
  }
  const normalized = M.normalizeDetail(detail)
  assert.equal(normalized.labels.length, 20)
  assert.equal(normalized.assignees.length, 10)
  assert.equal(normalized.reviewRequests.length, 20)
  assert.equal(normalized.reviewRequestRefs.length, 20)
  assert.equal(normalized.assignees[0], "user-0")
  assert.equal(normalized.reviewRequestRefs[19], "org/team-19")
  const empty = M.normalizeDetail({ repo: "acme/app", number: 9, url: "https://github.com/acme/app/pull/9" })
  assert.deepEqual(empty.assignees, [])
  assert.deepEqual(empty.reviewRequestRefs, [])
  assert.deepEqual(empty.local, {
    configured: false, root: "", checkout: "", dirty: false, worktree: "", worktreeExists: false
  })
})

test("parseList normalizes inbox notifications, mentions and assigned issues", () => {
  const parsed = M.parseList(JSON.stringify({
    ok: true,
    viewer: "alice",
    inbox: {
      notifications: [
        {
          id: "9001", repo: "acme/app", number: 3, title: "Ping",
          url: "https://github.com/acme/app/pull/3", kind: "notification",
          type: "pr", reason: "mention", isPrivate: false, unread: true,
          updatedAt: "2026-12-29T12:00:00Z"
        },
        {
          id: "9002", repo: "acme/priv", number: 4, title: "Secret",
          url: "https://github.com/acme/priv/issues/4", kind: "notification",
          type: "issue", reason: "assign", isPrivate: true, unread: true,
          updatedAt: "2026-12-29T11:00:00Z"
        },
        {
          id: "bad", repo: "acme/app", number: 5, title: "Bad id",
          url: "https://github.com/acme/app/issues/5", kind: "notification", unread: true
        },
        {
          id: "9004", repo: "acme/app", number: 6, title: "Read",
          url: "https://github.com/acme/app/issues/6", kind: "notification", unread: false
        },
        {
          id: "9005", repo: "acme/../app", number: 7, title: "Bad repo",
          url: "https://github.com/acme/app/issues/7", kind: "notification", unread: true
        }
      ],
      mentions: [
        {
          repo: "beta/app", number: 7, title: "Mention", url: "https://github.com/beta/app/issues/7",
          kind: "mention", type: "issue", reason: "mention", author: "bob",
          updatedAt: "2026-12-29T10:00:00Z"
        },
        {
          repo: "beta/app", number: 7, title: "Duplicate", url: "https://github.com/beta/app/issues/7",
          kind: "mention", type: "issue", reason: "mention"
        },
        {
          repo: "beta/app", number: 8, title: "Bad url", url: "https://github.com/beta/app/pull/8/extra",
          kind: "mention", type: "issue"
        }
      ],
      assigned: [
        {
          repo: "acme/app", number: 8, title: "Assigned", url: "https://github.com/acme/app/issues/8",
          kind: "assigned", type: "issue", reason: "assigned", author: "carol"
        }
      ],
      totalNotifications: 6, totalMentions: 3, totalAssigned: 1,
      notificationsTruncated: true, mentionsTruncated: true, assignedTruncated: false,
      warning: "rate_limited"
    }
  }))
  assert.equal(parsed.ok, true)
  const inbox = parsed.data.inbox
  assert.equal(inbox.notifications.length, 2)
  assert.equal(inbox.notifications[0].id, "inbox:notification:9001")
  assert.equal(inbox.notifications[0].threadId, "9001")
  assert.equal(inbox.notifications[1].threadId, "9002")
  assert.equal(inbox.notifications[0].kind, "notification")
  assert.equal(inbox.notifications[0].type, "pr")
  assert.equal(inbox.notifications[0].unread, true)
  assert.equal(inbox.notifications[1].id, "inbox:notification:9002")
  assert.equal(inbox.notifications[1].isPrivate, true)
  assert.equal(inbox.notifications[1].url, "https://github.com/acme/priv/issues/4")
  assert.equal(inbox.mentions.length, 1)
  assert.equal(inbox.mentions[0].id, "inbox:mention:beta/app#7")
  assert.equal(inbox.mentions[0].author, "bob")
  assert.equal(inbox.assigned.length, 1)
  assert.equal(inbox.assigned[0].id, "inbox:assigned:acme/app#8")
  assert.equal(inbox.totalNotifications, 6)
  assert.equal(inbox.totalMentions, 3)
  assert.equal(inbox.notificationsTruncated, true)
  assert.equal(inbox.mentionsTruncated, true)
  assert.equal(inbox.assignedTruncated, false)
  assert.equal(inbox.warning, "rate_limited")
  assert.equal(M.validItemUrl("https://github.com/acme/app/issues/1"), "https://github.com/acme/app/issues/1")
  assert.equal(M.validItemUrl("https://github.com/acme/app/pull/1"), "https://github.com/acme/app/pull/1")
  assert.equal(M.validItemUrl("https://github.com/acme/app/issues/1/extra"), "")
  const owners = M.filterOptions(parsed.data).map(option => option.key)
  assert.ok(owners.includes("beta"))
  const decorated = M.decoratePr(inbox.notifications[0])
  assert.equal(decorated.id, "inbox:notification:9001")
  assert.equal(decorated.status, "inbox")
  assert.equal(M.prMatchesQuery(inbox.mentions[0], "mention"), true)
  const defaultInbox = M.parseList('{"ok":true}').data.inbox
  assert.deepEqual(defaultInbox.notifications, [])
  assert.deepEqual(defaultInbox.mentions, [])
  assert.deepEqual(defaultInbox.assigned, [])
  assert.equal(defaultInbox.warning, "")
})

test("buildRows appends non-empty inbox sections and filters inbox items", () => {
  const inbox = M.normalizeInbox({
    notifications: [
      { id: "9001", repo: "acme/app", number: 3, title: "Ping", url: "https://github.com/acme/app/pull/3",
        kind: "notification", type: "pr", reason: "mention", updatedAt: "2026-12-29T12:00:00Z" }
    ],
    mentions: [
      { repo: "beta/app", number: 7, title: "Mention", url: "https://github.com/beta/app/issues/7",
        kind: "mention", type: "issue", reason: "mention", author: "bob", updatedAt: "2026-12-29T10:00:00Z" }
    ]
  })
  const rows = M.buildRows([], [], { groupBy: "none", inbox })
  assert.deepEqual(rows.map(row => row.type), ["section", "pr", "section", "pr"])
  assert.deepEqual(rows.map(row => row.key || row.titleKey), [
    "notifications", "inbox:notification:9001", "mentions", "inbox:mention:beta/app#7"
  ])
  assert.deepEqual(M.navIds(rows), ["inbox:notification:9001", "inbox:mention:beta/app#7"])
  const grouped = M.buildRows([], [], { groupBy: "owner", inbox })
  assert.ok(grouped.some(row => row.type === "group" && row.label === "beta"))
  assert.equal(M.filterVisible(inbox.mentions, { hidden: ["beta"] }).length, 0)
  assert.equal(M.filterVisible(inbox.mentions, { focusMode: true, focusOwners: ["beta"] }).length, 1)
  assert.equal(M.filterByQuery(inbox.mentions, "mention").length, 1)
  assert.equal(M.filterByQuery(inbox.notifications, "#3").length, 1)
  const summary = M.summary({ inbox }, { badge: "attention" })
  assert.equal(summary.notificationsCount, 1)
  assert.equal(summary.mentionsCount, 1)
  assert.equal(summary.assignedCount, 0)
  assert.equal(summary.inboxCount, 2)
  assert.equal(summary.count, 1)
  assert.equal(summary.active, true)
  const afterRead = M.summary({ inbox: M.normalizeInbox({}) }, { badge: "attention" })
  assert.equal(afterRead.count, 0)
  assert.equal(afterRead.active, false)
})

test("parseList normalizes recent merged and closed items", () => {
  const parsed = M.parseList(JSON.stringify({
    ok: true,
    recent: [
      {
        repo: "acme/app", number: 50, title: "Merged", url: "https://github.com/acme/app/pull/50",
        merged: true, mergedAt: "2026-12-29T12:00:00Z", closedAt: "2026-12-29T12:00:00Z",
        updatedAt: "2026-12-29T12:00:00Z", state: "MERGED", author: "alice"
      },
      {
        repo: "acme/app", number: 50, title: "Duplicate", url: "https://github.com/acme/app/pull/50",
        merged: true, mergedAt: "2026-12-29T12:00:00Z"
      },
      {
        repo: "beta/app", number: 51, title: "Closed private", url: "https://github.com/beta/app/pull/51",
        merged: false, closedAt: "2026-12-29T11:00:00Z", updatedAt: "2026-12-29T11:00:00Z",
        state: "CLOSED", isPrivate: true, author: "bob"
      },
      { repo: "acme/../bad", number: 52, title: "Bad", url: "https://github.com/acme/app/pull/52" },
      { repo: "acme/app", number: 0, title: "Zero", url: "https://github.com/acme/app/pull/0" }
    ],
    totalRecent: 5,
    recentTruncated: true
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.data.recent.length, 2)
  assert.equal(parsed.data.totalRecent, 5)
  assert.equal(parsed.data.recentTruncated, true)
  const first = parsed.data.recent[0]
  assert.equal(first.id, "recent:acme/app#50")
  assert.equal(first.merged, true)
  assert.equal(first.recent, true)
  assert.equal(first.kind, "recent")
  const second = parsed.data.recent[1]
  assert.equal(second.id, "recent:beta/app#51")
  assert.equal(second.merged, false)
  assert.equal(second.isPrivate, true)
  assert.equal(second.state, "CLOSED")
  const decorated = M.decoratePr(first)
  assert.equal(decorated.id, "recent:acme/app#50")
  assert.equal(decorated.status, "merged")
  assert.equal(decorated.mergeReady, false)
  assert.equal(M.decoratePr(second).status, "closed")
  const rows = M.buildRows([], [], { groupBy: "none", recent: parsed.data.recent })
  assert.deepEqual(rows.map(row => row.type), ["section", "pr", "pr"])
  assert.equal(rows[0].key, "recent")
  assert.equal(rows[0].titleKey, "section.recent")
  assert.deepEqual(M.navIds(rows), ["recent:acme/app#50", "recent:beta/app#51"])
  const hidden = M.filterVisible(parsed.data.recent, { hidden: ["beta"] })
  assert.deepEqual(hidden.map(item => item.number), [50])
  const summary = M.summary({ recent: parsed.data.recent, inbox: M.normalizeInbox({}) }, { badge: "attention" })
  assert.equal(summary.count, 0)
  assert.equal(summary.active, false)
})

test("filterRecent enforces window, limit and sorting; recentSummary uses timezone day buckets", () => {
  const now = "2026-12-30T12:00:00Z"
  const items = [
    { repo: "acme/app", number: 1, title: "one hour", url: "https://github.com/acme/app/pull/1",
      merged: true, mergedAt: "2026-12-30T11:00:00Z", updatedAt: "2026-12-30T11:00:00Z" },
    { repo: "acme/app", number: 2, title: "71h old", url: "https://github.com/acme/app/pull/2",
      merged: false, closedAt: "2026-12-27T13:00:00Z", updatedAt: "2026-12-27T13:00:00Z" },
    { repo: "acme/app", number: 3, title: "73h old", url: "https://github.com/acme/app/pull/3",
      merged: true, mergedAt: "2026-12-27T11:00:00Z", updatedAt: "2026-12-27T11:00:00Z" },
    { repo: "acme/app", number: 4, title: "far future", url: "https://github.com/acme/app/pull/4",
      merged: false, closedAt: "2026-12-31T00:00:00Z", updatedAt: "2026-12-31T00:00:00Z" }
  ]
  const filtered = M.filterRecent(items, { now })
  assert.deepEqual(filtered.map(item => item.number), [1, 2])
  assert.equal(filtered[0].recentAt, "2026-12-30T11:00:00.000Z")
  assert.equal(filtered[1].recentAt, "2026-12-27T13:00:00.000Z")
  assert.equal(M.filterRecent(items, { now, windowHours: 24 }).map(item => item.number).join(","), "1")
  const many = Array.from({ length: 12 }, (_, i) => ({
    repo: "acme/app", number: 10 + i, title: `n${i}`, url: `https://github.com/acme/app/pull/${10 + i}`,
    merged: true, mergedAt: `2026-12-30T${String(10 - Math.floor(i / 2)).padStart(2, "0")}:${i % 2 ? "30" : "00"}:00Z`,
    updatedAt: "2026-12-30T11:00:00Z"
  }))
  assert.equal(M.filterRecent(many, { now }).length, 10)
  assert.equal(M.filterRecent(many, { now, maxItems: 3 }).length, 3)
  assert.equal(M.filterRecent(items, { now, maxItems: 0 }).length, 0)
  assert.equal(M.RECENT_WINDOW_HOURS, 72)
  assert.equal(M.RECENT_MAX_ITEMS, 10)

  const dayNow = "2026-12-30T02:00:00Z"
  const dayItems = [
    { repo: "acme/app", number: 20, title: "late merged", url: "https://github.com/acme/app/pull/20",
      merged: true, mergedAt: "2026-12-29T23:30:00Z", updatedAt: "2026-12-29T23:30:00Z" },
    { repo: "acme/app", number: 21, title: "evening closed", url: "https://github.com/acme/app/pull/21",
      merged: false, closedAt: "2026-12-29T21:00:00Z", updatedAt: "2026-12-29T21:00:00Z" },
    { repo: "acme/app", number: 22, title: "old", url: "https://github.com/acme/app/pull/22",
      merged: true, mergedAt: "2026-12-26T10:00:00Z", updatedAt: "2026-12-26T10:00:00Z" }
  ]
  const utc = M.recentSummary(dayItems, { now: dayNow, timezoneOffsetMinutes: 0 })
  assert.equal(utc.windowTotal, 2)
  assert.equal(utc.todayMerged, 0)
  assert.equal(utc.todayClosed, 0)
  assert.equal(utc.dayStart, "2026-12-30T00:00:00.000Z")
  const west = M.recentSummary(dayItems, { now: dayNow, timezoneOffsetMinutes: -180 })
  assert.equal(west.todayMerged, 1)
  assert.equal(west.todayClosed, 1)
  assert.equal(west.todayTotal, 2)
  const east = M.recentSummary(dayItems, { now: dayNow, timezoneOffsetMinutes: 120 })
  assert.equal(east.todayMerged, 1)
  assert.equal(east.todayClosed, 0)
  assert.equal(east.todayTotal, 1)
  assert.equal(M.localDayStart(Date.parse(dayNow), -180), Date.parse("2026-12-29T03:00:00Z"))
})

test("hosts scope URLs and multi-account metadata", () => {
  assert.equal(M.validHost("GHE.Example.COM"), "ghe.example.com")
  assert.equal(M.validHost("github.com"), "github.com")
  assert.equal(M.validHost("https://ghe.example.com"), "")
  assert.equal(M.validHost("ghe.example.com/path"), "")
  assert.equal(M.validHost("ghe.example.com:443"), "")
  assert.equal(M.validHost("bad host"), "")
  assert.equal(M.validUrl("https://ghe.example.com/acme/app/pull/1", "ghe.example.com"), "https://ghe.example.com/acme/app/pull/1")
  assert.equal(M.validUrl("https://github.com/acme/app/pull/1", "ghe.example.com"), "")
  assert.equal(M.validUrl("https://ghe.example.com/acme/app/pull/1"), "")
  assert.equal(M.validItemUrl("https://ghe.example.com/acme/app/issues/2", "ghe.example.com"), "https://ghe.example.com/acme/app/issues/2")
  assert.equal(M.validItemUrl("https://github.com/acme/app/issues/2", "ghe.example.com"), "")

  const parsed = M.parseList(JSON.stringify({
    ok: true,
    host: "ghe.example.com",
    account: "bob",
    viewer: "bob",
    accounts: [
      { host: "github.com", login: "alice", active: true },
      { host: "ghe.example.com", login: "bob", active: true },
      { host: "ghe.example.com", login: "bob", active: true },
      { host: "bad host", login: "x" },
      { host: "ghe.example.com", login: "" }
    ],
    authored: [
      { repo: "acme/app", number: 1, title: "Enterprise", url: "https://ghe.example.com/acme/app/pull/1", checks: { state: "success", passed: 1, total: 1 } },
      { repo: "acme/app", number: 2, title: "Wrong host", url: "https://github.com/acme/app/pull/2" }
    ],
    reviewRequests: [],
    recent: [
      { repo: "acme/app", number: 3, title: "Merged", url: "https://ghe.example.com/acme/app/pull/3", merged: true, mergedAt: "2026-12-29T10:00:00Z" },
      { repo: "acme/app", number: 4, title: "Wrong host", url: "https://github.com/acme/app/pull/4", merged: true }
    ],
    inbox: {
      notifications: [
        { id: "9001", repo: "acme/app", number: 5, title: "Ping", url: "https://ghe.example.com/acme/app/issues/5", kind: "notification", type: "issue", unread: true },
        { id: "9002", repo: "acme/app", number: 6, title: "Wrong host", url: "https://github.com/acme/app/issues/6", kind: "notification", type: "issue", unread: true }
      ],
      mentions: [
        { repo: "acme/app", number: 7, title: "Mention", url: "https://ghe.example.com/acme/app/issues/7", kind: "mention", type: "issue" }
      ]
    }
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.data.host, "ghe.example.com")
  assert.equal(parsed.data.account, "bob")
  assert.deepEqual(parsed.data.accounts, [
    { platform: "github", host: "github.com", login: "alice", active: true },
    { platform: "github", host: "ghe.example.com", login: "bob", active: true }
  ])
  assert.deepEqual(parsed.data.authored.map(item => item.number), [1])
  assert.deepEqual(parsed.data.recent.map(item => item.number), [3])
  assert.deepEqual(parsed.data.inbox.notifications.map(item => item.number), [5])
  assert.deepEqual(parsed.data.inbox.mentions.map(item => item.number), [7])

  const defaultHost = M.parseList(JSON.stringify({
    ok: true,
    authored: [
      { repo: "acme/app", number: 1, title: "Enterprise", url: "https://ghe.example.com/acme/app/pull/1" }
    ]
  }))
  assert.equal(defaultHost.data.host, "github.com")
  assert.deepEqual(defaultHost.data.accounts, [])
  assert.equal(defaultHost.data.authored.length, 0)

  const detail = M.parseDetail(JSON.stringify({
    ok: true,
    pr: {
      host: "ghe.example.com",
      repo: "acme/app",
      number: 9,
      title: "Detail",
      url: "https://ghe.example.com/acme/app/pull/9",
      checks: {
        state: "success", passed: 2, total: 2,
        items: [
          { name: "ci", state: "passed", raw: "SUCCESS", url: "https://ghe.example.com/acme/app/runs/1" },
          { name: "bad", state: "passed", raw: "SUCCESS", url: "https://github.com/acme/app/runs/2" }
        ]
      }
    }
  }))
  assert.equal(detail.ok, true)
  assert.equal(detail.pr.host, "ghe.example.com")
  assert.equal(detail.pr.url, "https://ghe.example.com/acme/app/pull/9")
  assert.equal(detail.pr.checkItems[0].url, "https://ghe.example.com/acme/app/runs/1")
  assert.equal(detail.pr.checkItems[1].url, "")
})

test("GitLab platform validates merge request URLs and accounts", () => {
  assert.equal(M.validRepo("group/project"), "group/project")
  assert.equal(M.validRepo("group/sub/project"), "group/sub/project")
  assert.equal(M.validUrl("https://gitlab.com/group/project/-/merge_requests/5", "gitlab.com", "gitlab"), "https://gitlab.com/group/project/-/merge_requests/5")
  assert.equal(M.validUrl("https://gitlab.com/group/sub/project/-/merge_requests/5", "gitlab.com", "gitlab"), "https://gitlab.com/group/sub/project/-/merge_requests/5")
  assert.equal(M.validUrl("https://github.com/group/project/pull/5", "gitlab.com", "gitlab"), "")
  assert.equal(M.validUrl("https://gitlab.com/group/project/-/merge_requests/5"), "")
  assert.equal(M.validItemUrl("https://gitlab.com/group/project/-/issues/3", "gitlab.com", "gitlab"), "https://gitlab.com/group/project/-/issues/3")
  assert.equal(M.validItemUrl("https://github.com/group/project/pull/5", "gitlab.com", "gitlab"), "")

  const parsed = M.parseList(JSON.stringify({
    ok: true,
    platform: "gitlab",
    host: "gitlab.com",
    account: "gluser",
    viewer: "gluser",
    accounts: [
      { platform: "gitlab", host: "gitlab.com", login: "gluser", active: true },
      { platform: "github", host: "github.com", login: "alice", active: true }
    ],
    authored: [
      { repo: "group/project", number: 5, title: "MR", url: "https://gitlab.com/group/project/-/merge_requests/5", checks: { state: "failure", failed: 1, total: 1 } },
      { repo: "group/project", number: 6, title: "Wrong host", url: "https://github.com/group/project/pull/6" }
    ],
    reviewRequests: []
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.data.platform, "gitlab")
  assert.equal(parsed.data.host, "gitlab.com")
  assert.equal(parsed.data.account, "gluser")
  assert.deepEqual(parsed.data.accounts, [
    { platform: "gitlab", host: "gitlab.com", login: "gluser", active: true },
    { platform: "github", host: "github.com", login: "alice", active: true }
  ])
  assert.deepEqual(parsed.data.authored.map(item => item.number), [5])
  assert.equal(parsed.data.authored[0].checks.state, "failure")

  const detail = M.parseDetail(JSON.stringify({
    ok: true,
    pr: {
      platform: "gitlab",
      host: "gitlab.com",
      repo: "group/project",
      number: 5,
      title: "MR",
      url: "https://gitlab.com/group/project/-/merge_requests/5",
      checks: {
        state: "failure", passed: 1, failed: 1, total: 2,
        items: [
          { name: "test", state: "passed", raw: "success", url: "https://gitlab.com/group/project/-/jobs/1" },
          { name: "lint", state: "failed", raw: "failed", url: "https://github.com/group/project/-/jobs/2" }
        ]
      }
    }
  }))
  assert.equal(detail.ok, true)
  assert.equal(detail.pr.platform, "gitlab")
  assert.equal(detail.pr.host, "gitlab.com")
  assert.equal(detail.pr.url, "https://gitlab.com/group/project/-/merge_requests/5")
  assert.equal(detail.pr.checkItems[0].url, "https://gitlab.com/group/project/-/jobs/1")
  assert.equal(detail.pr.checkItems[1].url, "")
})

test("docket clock marks overdue review requests and snoozed state is inert for the bar", () => {
  const now = "2026-12-30T12:00:00Z"
  const reviewOld = pr({ number: 1, createdAt: "2026-12-29T10:00:00Z", updatedAt: "2026-12-30T11:00:00Z" })
  const reviewFresh = pr({ number: 2, createdAt: "2026-12-30T03:00:00Z", updatedAt: "2026-12-30T11:00:00Z" })
  const mineOld = pr({ number: 3, createdAt: "2026-12-20T10:00:00Z", updatedAt: "2026-12-30T11:00:00Z" })
  const oldInfo = M.docketInfo(reviewOld, "me", { now })
  assert.equal(oldInfo.overdue, true)
  assert.equal(oldInfo.waitingOn, "me")
  assert.equal(oldInfo.ageHours, 26)
  assert.equal(oldInfo.dueHours, 24)
  assert.equal(M.docketInfo(reviewFresh, "me", { now }).overdue, false)
  assert.equal(M.docketInfo(mineOld, "others", { now }).overdue, false)
  assert.equal(M.docketInfo(reviewOld, "me", { now, dueHours: 48 }).overdue, false)
  assert.equal(M.docketInfo({ createdAt: "", updatedAt: "2026-12-29T10:00:00Z" }, "me", { now }).overdue, true)
  assert.equal(M.docketOverdueCount([reviewOld, reviewFresh], { now }), 1)
  assert.equal(M.docketOverdueCount([reviewOld], { now, dueHours: 48 }), 0)
  assert.equal(M.DOCKET_DEFAULT_DUE_HOURS, 24)

  const parsed = M.parseList(JSON.stringify({ ok: true, snoozedCount: 2, snoozedHidden: 1 }))
  assert.equal(parsed.data.snoozedCount, 2)
  assert.equal(parsed.data.snoozedHidden, 1)
  const defaulted = M.parseList('{"ok":true}')
  assert.equal(defaulted.data.snoozedCount, 0)
  assert.equal(defaulted.data.snoozedHidden, 0)
  const summary = M.summary({
    authored: [M.decoratePr(mineOld)],
    reviewRequests: [M.decoratePr(reviewOld)],
    inbox: M.normalizeInbox({})
  }, { badge: "attention" })
  assert.equal(summary.reviewCount, 1)
  assert.equal(summary.count, 1)
  const withSnoozed = M.summary({
    authored: [],
    reviewRequests: [],
    inbox: M.normalizeInbox({}),
    snoozedCount: 4
  }, { badge: "attention" })
  assert.equal(withSnoozed.count, 0)
  assert.equal(withSnoozed.active, false)
})

test("normalizeDetail caps and orders review threads", () => {
  const threads = Array.from({ length: 60 }, (_, i) => ({
    id: `PRRT_thread_${i}`,
    path: `src/f${String(i).padStart(2, "0")}.ts`,
    line: i + 1,
    originalLine: i + 1,
    isResolved: i % 2 === 0,
    isOutdated: i === 1,
    commentsTotal: 5,
    comments: Array.from({ length: 5 }, (_, c) => ({
      author: `u${c}`,
      body: "x".repeat(400),
      createdAt: "2026-12-29T10:00:00Z"
    }))
  }))
  threads.push({ id: "bad id", path: "ignored.ts", isResolved: false })
  threads.push({ id: "PRRT_valid", path: "", isResolved: false })
  const normalized = M.normalizeDetail({
    repo: "acme/app",
    number: 9,
    url: "https://github.com/acme/app/pull/9",
    inlineThreads: 60,
    threads
  })
  assert.equal(normalized.threads.length, 50)
  assert.equal(normalized.threads[0].isResolved, false)
  assert.equal(normalized.threads[49].isResolved, true)
  assert.equal(normalized.openThreads, 25)
  assert.equal(normalized.threadsTruncated, false)
  assert.ok(normalized.threads.every(thread => thread.comments.length <= 3))
  assert.ok(normalized.threads.every(thread => thread.comments.every(comment => comment.body.length === 300)))
  assert.equal(normalized.threads[0].commentsTotal, 5)
  const minimal = M.normalizeDetail({
    repo: "acme/app", number: 10, url: "https://github.com/acme/app/pull/10",
    threads: [{ id: "PRRT_one", path: "a.ts", line: -2, isResolved: false, commentsTotal: 0 }]
  })
  assert.equal(minimal.openThreads, 1)
  assert.equal(minimal.threads[0].line, 0)
  assert.deepEqual(minimal.threads[0].comments, [])
  assert.equal(minimal.threadsTruncated, false)
})

test("parseAction normalizes success and failures", () => {
  assert.deepEqual(M.parseAction('{"ok":true,"message":"done"}'), { ok: true, message: "done" })
  assert.deepEqual(M.parseAction('{"ok":true,"message":"queued","queued":true}'), { ok: true, message: "queued", queued: true })
  assert.deepEqual(
    M.parseAction('{"ok":true,"message":"ready","path":"/home/u/Projects/app-pr-1","mode":"worktree"}'),
    { ok: true, message: "ready", path: "/home/u/Projects/app-pr-1", mode: "worktree" }
  )
  assert.equal(M.parseAction('{"ok":false,"error":"action_failed","message":"blocked"}').error, "action_failed")
  assert.equal(M.parseAction("").error, "action_failed")
  assert.equal(M.parseAction('{"ok":false,"error":"weird"}').error, "api_error")
})

test("allowedEvents and eventCounts filter by kind", () => {
  const events = [
    { kind: "review_request" },
    { kind: "ci_failed" },
    { kind: "ready" }
  ]
  assert.equal(M.allowedEvents(events, { notifyReviewRequests: false }).length, 2)
  assert.equal(M.allowedEvents(events, { notifyFailures: false, notifyReady: false }).length, 1)
  assert.deepEqual(M.eventCounts(events), { review_request: 1, ci_failed: 1, ready: 1 })
})

test("filterOptions lists all, the viewer and org owners, and filterByOwner filters both ways", () => {
  const data = {
    viewer: "machadoah",
    authored: [
      pr({ repo: "machadoah/personal", number: 1 }),
      pr({ repo: "northwind/app", number: 2 }),
      pr({ repo: "northwind/terraform", number: 3 })
    ],
    reviewRequests: [
      pr({ repo: "acme/web", number: 4 }),
      pr({ repo: "northwind/other", number: 5 })
    ]
  }
  const options = M.filterOptions(data)
  assert.deepEqual(options.map(item => item.key), ["all", "machadoah", "acme", "northwind"])
  assert.equal(options[0].labelKey, "filter.all")
  assert.equal(options[1].label, "@machadoah")
  assert.equal(options[1].isViewer, true)
  assert.equal(options[3].label, "northwind")

  assert.equal(M.ownerOf(pr({ repo: "northwind/app" })), "northwind")
  assert.equal(M.ownerOf(pr({ repo: "no-slash" })), "")

  assert.equal(M.filterByOwner(data.authored, "all").length, 3)
  assert.deepEqual(M.filterByOwner(data.authored, "machadoah").map(item => item.number), [1])
  assert.deepEqual(M.filterByOwner(data.authored, "northwind").map(item => item.number), [2, 3])
  assert.deepEqual(M.filterByOwner(data.reviewRequests, "northwind").map(item => item.number), [5])
  assert.deepEqual(M.filterByOwner(data.authored, "acme"), [])
})

test("filterOptions without a viewer keeps only all plus owners", () => {
  const options = M.filterOptions({
    viewer: "",
    authored: [pr({ repo: "acme/app", number: 1 })],
    reviewRequests: []
  })
  assert.deepEqual(options.map(item => item.key), ["all", "acme"])
  assert.deepEqual(M.filterOptions(null).map(item => item.key), ["all"])
})

test("buildRows groups by owner or repo while keeping navigation flat", () => {
  const authored = [
    M.decoratePr(pr({ repo: "acme/web", number: 3 })),
    M.decoratePr(pr({ repo: "acme/app", number: 2 })),
    M.decoratePr(pr({ repo: "beta/tool", number: 1 }))
  ]
  const groups = M.buildRows(authored, [], { groupBy: "owner" })
  assert.deepEqual(groups.map(row => row.type), ["section", "group", "pr", "pr", "group", "pr"])
  assert.equal(groups[0].count, 3)
  assert.equal(groups[1].label, "acme")
  assert.equal(groups[1].count, 2)
  assert.equal(groups[4].label, "beta")
  assert.deepEqual(M.navIds(groups), ["acme/web#3", "acme/app#2", "beta/tool#1"])
  assert.equal(M.rowIndex(groups, "beta/tool#1"), 5)
  assert.equal(M.nextId(groups, "acme/web#3", 1), "acme/app#2")
  assert.equal(M.findPr(groups, "admin/x#9"), null)

  const repos = M.buildRows(authored, [], { groupBy: "repo" })
  assert.deepEqual(repos.filter(row => row.type === "group").map(row => row.label), ["acme/app", "acme/web", "beta/tool"])
  assert.deepEqual(M.buildRows(authored, [], { groupBy: "none" }).map(row => row.type), ["section", "pr", "pr", "pr"])
  assert.deepEqual(M.buildRows(authored, [], { groupBy: "bogus" }).map(row => row.type), ["section", "pr", "pr", "pr"])
})

test("filterByQuery matches title, repo, number, author and multiple tokens", () => {
  const list = [
    pr({ title: "Fix login bug", repo: "acme/web", number: 42, author: "alice" }),
    pr({ title: "Add billing", repo: "beta/app", number: 7, author: "bob" }),
    pr({ title: "<img src=x>", repo: "acme/api", number: 99, author: "carol" })
  ]
  assert.equal(M.filterByQuery(list, "").length, 3)
  assert.equal(M.filterByQuery(list, "   ").length, 3)
  assert.deepEqual(M.filterByQuery(list, "LOGIN").map(item => item.number), [42])
  assert.deepEqual(M.filterByQuery(list, "acme/web").map(item => item.number), [42])
  assert.deepEqual(M.filterByQuery(list, "#7").map(item => item.number), [7])
  assert.deepEqual(M.filterByQuery(list, "42").map(item => item.number), [42])
  assert.deepEqual(M.filterByQuery(list, "bob").map(item => item.number), [7])
  assert.deepEqual(M.filterByQuery(list, "acme carol").map(item => item.number), [99])
  assert.deepEqual(M.filterByQuery(list, "<img").map(item => item.number), [99])
  assert.deepEqual(M.filterByQuery(list, "nope"), [])
  assert.equal(M.prMatchesQuery(null, "x"), false)

  const owners = M.filterByOwner(list, "acme")
  assert.deepEqual(M.filterByQuery(owners, "api").map(item => item.number), [99])
})

test("parseRuleList validates, normalizes and dedupes hidden/focus rules", () => {
  assert.deepEqual(
    M.parseRuleList(["acme", "!acme/keep", " acme ", "acme/app", "bad name", "a/b/c", "acme/../x", "!bad;", "", null, 42]),
    ["acme", "!acme/keep", "acme/app"]
  )
  assert.deepEqual(M.parseRuleList("acme, !acme/keep\nbeta/repo"), ["acme", "!acme/keep", "beta/repo"])
  assert.deepEqual(M.parseRuleList(""), [])
  assert.deepEqual(M.parseRuleList({}), [])
  assert.deepEqual(M.parseRuleList(null), [])
  assert.deepEqual(M.parseRuleList(Array.from({ length: 150 }, (_, index) => `org${index}`)).length, 100)
})

test("hidden rules honor orgs, repo overrides and explicit exceptions", () => {
  const app = pr({ repo: "acme/app" })
  const keep = pr({ repo: "acme/keep" })
  const secret = pr({ repo: "acme/secret" })
  const other = pr({ repo: "beta/app" })

  assert.equal(M.isHiddenPr(app, ["acme"]), true)
  assert.equal(M.isHiddenPr(keep, ["acme", "!acme/keep"]), false)
  assert.equal(M.isHiddenPr(app, ["acme", "!acme/keep"]), true)
  assert.equal(M.isHiddenPr(other, ["acme", "!acme/keep"]), false)
  assert.equal(M.isHiddenPr(pr({ repo: "ACME/App" }), ["acme"]), true)
  assert.equal(M.isHiddenPr(secret, ["acme", "acme/secret", "!acme/keep"]), true)
  assert.equal(M.isHiddenPr(keep, ["acme", "acme/keep", "!acme/keep"]), true)
  assert.equal(M.isHiddenPr(keep, ["!acme/keep"]), false)
  assert.equal(M.isHiddenPr(keep, []), false)
  assert.equal(M.isHiddenPr(keep, M.parseRuleList("acme, !acme/keep")), false)
})

test("focus mode filters by multiple owners/repos and negative rules", () => {
  const app = pr({ repo: "acme/app" })
  const secret = pr({ repo: "acme/secret" })
  const betaRepo = pr({ repo: "beta/repo" })
  const betaOther = pr({ repo: "beta/other" })

  assert.equal(M.isInFocus(app, false, ["acme"]), true)
  assert.equal(M.isInFocus(app, true, []), true)
  assert.equal(M.isInFocus(app, true, ["acme"]), true)
  assert.equal(M.isInFocus(betaOther, true, ["acme"]), false)
  assert.equal(M.isInFocus(app, true, ["acme", "beta/repo", "!acme/secret"]), true)
  assert.equal(M.isInFocus(secret, true, ["acme", "beta/repo", "!acme/secret"]), false)
  assert.equal(M.isInFocus(betaRepo, true, ["acme", "beta/repo", "!acme/secret"]), true)
  assert.equal(M.isInFocus(betaOther, true, ["acme", "beta/repo", "!acme/secret"]), false)
  assert.equal(M.isInFocus(app, true, ["!acme"]), false)
  assert.equal(M.isInFocus(betaOther, true, ["!acme"]), true)
})

test("filterVisible combines hidden rules, focus mode and event-shaped rows", () => {
  const list = [
    pr({ repo: "acme/app", number: 1 }),
    pr({ repo: "acme/keep", number: 2 }),
    pr({ repo: "acme/secret", number: 3 }),
    pr({ repo: "beta/app", number: 4 }),
    pr({ repo: "beta/repo", number: 5 })
  ]
  const visible = M.filterVisible(list, {
    hidden: ["acme", "!acme/keep", "acme/secret"],
    focusMode: true,
    focusOwners: ["acme", "beta/repo"]
  })
  assert.deepEqual(visible.map(item => item.number), [2, 5])
  assert.equal(M.isPrVisible({ repo: "acme/app", kind: "review_request" }, {
    hidden: ["acme"],
    focusMode: false,
    focusOwners: []
  }), false)
  assert.equal(M.isPrVisible({ repo: "acme/keep" }, {
    hidden: ["acme", "!acme/keep"],
    focusMode: false,
    focusOwners: []
  }), true)
})

test("parseExtras normalizes actions, alerts, repos and contributions", () => {
  const parsed = M.parseExtras(JSON.stringify({
    ok: true,
    platform: "github",
    host: "github.com",
    account: "tester",
    actions: { items: [
      { kind: "action", repo: "acme/web", runId: 501, title: "CI", actionState: "failing",
        url: "https://github.com/acme/web/actions/runs/501", updatedAt: "2026-12-29T10:00:00Z" },
      { kind: "action", repo: "bad/../repo", runId: 2 }
    ], total: 2, truncated: false, warning: "" },
    alerts: { items: [
      { kind: "alert", alertKind: "dependabot", repo: "acme/web", number: 7,
        title: "lodash", severity: "high", url: "https://github.com/acme/web/security/dependabot/7" }
    ], total: 1, summary: { critical: 0, high: 1, medium: 0, low: 0, total: 1 }, warning: "" },
    repos: [{ repo: "acme/web", isPrivate: false, pushedAt: "2026-12-29T10:00:00Z",
      release: { name: "v2", tag: "v2.0.0", publishedAt: "2026-12-20T10:00:00Z",
        url: "https://github.com/acme/web/releases/tag/v2.0.0" },
      commit: { branch: "main", sha: "a".repeat(40), message: "Fix", date: "2026-12-29T09:00:00Z",
        url: "https://github.com/acme/web/commit/" + "a".repeat(40) } }],
    contributions: { total: 7, weeks: [{ days: [{ date: "2026-12-29", count: 3 }] }] }
  }), "github.com", "github")
  assert.equal(parsed.ok, true)
  assert.equal(parsed.data.actions.items.length, 1)
  assert.equal(parsed.data.actions.items[0].status, "failing")
  assert.equal(parsed.data.alerts.items[0].severity, "high")
  assert.equal(parsed.data.repos[0].release.tag, "v2.0.0")
  assert.equal(parsed.data.contributions.weeks[0].days[0].count, 3)
  const rows = M.buildRows([], [], {
    groupBy: "none",
    extras: { actions: parsed.data.actions.items, alerts: parsed.data.alerts.items }
  })
  assert.deepEqual(rows.map(row => row.key).filter(key => key === "actions" || key === "alerts"), ["actions", "alerts"])
  assert.equal(M.parseExtras("nope").ok, false)
})

test("parseActionDetail normalizes jobs and URLs", () => {
  const parsed = M.parseActionDetail(JSON.stringify({
    ok: true,
    detail: {
      platform: "github", host: "github.com", repo: "acme/app", runId: 501,
      total: 2,
      jobs: [
        { id: 1, name: "build", status: "completed", conclusion: "failure", state: "failed",
          url: "https://github.com/acme/app/actions/runs/501/job/1" },
        { id: 2, name: "test", status: "completed", conclusion: "success", state: "passed",
          url: "https://evil.invalid/job" }
      ]
    }
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.detail.jobs.length, 2)
  assert.equal(parsed.detail.jobs[0].state, "failed")
  assert.equal(parsed.detail.jobs[1].url, "")
  assert.equal(M.parseActionDetail("nope").ok, false)
})

test("normalizeIssue keeps timeline and available picker fields", () => {
  const issue = M.normalizeIssue({
    platform: "github", host: "github.com", repo: "acme/app", number: 12,
    title: "Issue", url: "https://github.com/acme/app/issues/12",
    state: "CLOSED", stateReason: "COMPLETED",
    comments: [{ author: "bob", body: "One", createdAt: "2026-12-29T10:00:00Z" }],
    labels: ["bug"], assignees: ["bob"],
    availableLabels: ["bug", "triage"],
    availableAssignees: ["alice", "bob"],
    timeline: [
      { kind: "comment", author: "bob", body: "One", createdAt: "2026-12-29T10:00:00Z" },
      { kind: "labeled", author: "alice", body: "bug", createdAt: "2026-12-29T11:00:00Z" }
    ]
  })
  assert.equal(issue.stateReason, "COMPLETED")
  assert.deepEqual(issue.availableLabels, ["bug", "triage"])
  assert.deepEqual(issue.availableAssignees, ["alice", "bob"])
  assert.deepEqual(issue.timeline.map(item => item.kind), ["comment", "labeled"])
})

test("parseThreadDetail normalizes comments and hunk lines", () => {
  const parsed = M.parseThreadDetail(JSON.stringify({
    ok: true,
    thread: {
      id: "PRRT_a", path: "src/a.py", line: 11,
      isResolved: false, isOutdated: true, commentsTotal: 3,
      comments: [
        { author: "carol", body: "First", createdAt: "2026-12-30T10:00:00Z" },
        { author: "dave", body: "Second" }
      ],
      hunk: [
        { kind: "hunk", oldLine: 0, newLine: 0, text: "@@ -10,2 +10,3 @@" },
        { kind: "add", oldLine: 0, newLine: 11, text: "new line" },
        { kind: "bogus", oldLine: 10, newLine: 10, text: "same" }
      ]
    }
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.thread.id, "PRRT_a")
  assert.equal(parsed.thread.comments.length, 2)
  assert.equal(parsed.thread.commentsTotal, 3)
  assert.deepEqual(parsed.thread.hunk.map(line => line.kind), ["hunk", "add", "ctx"])
  assert.equal(M.parseThreadDetail("nope").ok, false)
  assert.equal(M.parseThreadDetail(JSON.stringify({ ok: false, error: "not_found" })).error, "not_found")
})

test("parseFileDiff validates diff lines and clamps limits", () => {
  const parsed = M.parseFileDiff(JSON.stringify({
    ok: true,
    file: {
      repo: "acme/app", number: 12, path: "src/a.py", changeType: "MODIFIED",
      additions: 1, deletions: 1,
      lines: [
        { kind: "hunk", oldLine: 0, newLine: 0, text: "@@ -1 +1 @@" },
        { kind: "del", oldLine: 10, newLine: 0, text: "old" },
        { kind: "add", oldLine: 0, newLine: 10, text: "new" },
        { kind: "ctx", oldLine: 11, newLine: 11, text: "same" }
      ]
    }
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.file.path, "src/a.py")
  assert.deepEqual(parsed.file.lines.map(line => line.kind), ["hunk", "del", "add", "ctx"])
  assert.equal(parsed.file.lines[2].newLine, 10)
  assert.equal(M.parseFileDiff("nope").ok, false)
  assert.equal(M.parseFileDiff(JSON.stringify({ ok: false, error: "not_found" })).error, "not_found")
})

test("parseIssue validates issue detail and actions shape", () => {
  const parsed = M.parseIssue(JSON.stringify({
    ok: true,
    issue: {
      repo: "acme/app", number: 12, title: "Clean up", url: "https://github.com/acme/app/issues/12",
      body: "Body", state: "OPEN", author: "alice",
      labels: ["bug"], assignees: ["bob"],
      comments: [{ author: "bob", body: "On it", createdAt: "2026-12-29T10:00:00Z" }],
      commentsTotal: 1, updatedAt: "2026-12-29T10:00:00Z"
    }
  }))
  assert.equal(parsed.ok, true)
  assert.equal(parsed.issue.number, 12)
  assert.deepEqual(parsed.issue.labels, ["bug"])
  assert.equal(parsed.issue.comments[0].author, "bob")
  assert.equal(M.parseIssue(JSON.stringify({ ok: false, error: "not_found" })).error, "not_found")
  assert.equal(M.parseIssue(JSON.stringify({ ok: true, issue: { repo: "acme/app", number: 1, url: "https://evil/x" } })).ok, false)
})

test("inbox filters and query tokens cover reason and type", () => {
  const items = [
    { id: "a", reason: "mention", type: "pr", title: "One", repo: "acme/app", number: 1 },
    { id: "b", reason: "assign", type: "issue", title: "Two", repo: "acme/app", number: 2 },
    { id: "c", reason: "ci_activity", type: "pr", title: "Three", repo: "acme/app", number: 3 }
  ]
  assert.deepEqual(M.filterInbox(items, { reason: "mention" }).map(i => i.id), ["a"])
  assert.deepEqual(M.filterInbox(items, { type: "issue" }).map(i => i.id), ["b"])
  assert.deepEqual(M.filterInbox(items, { reason: "mention", type: "pr" }).map(i => i.id), ["a"])
  assert.deepEqual(M.filterByQuery(items, "reason:mention").map(i => i.id), ["a"])
  assert.deepEqual(M.filterByQuery(items, "type:issue").map(i => i.id), ["b"])
  assert.deepEqual(M.filterByQuery(items, "reason:ci_activity type:pr").map(i => i.id), ["c"])
})

test("validRepo and validUrl reject unsafe shapes", () => {
  assert.equal(M.validRepo("acme/app"), "acme/app")
  assert.equal(M.validRepo("acme/../app"), "")
  assert.equal(M.validRepo("acme/app;rm"), "")
  assert.equal(M.validUrl("https://github.com/acme/app/pull/1"), "https://github.com/acme/app/pull/1")
  assert.equal(M.validUrl("http://github.com/acme/app/pull/1"), "")
  assert.equal(M.validUrl("https://github.com.evil/acme/app/pull/1"), "")
})
