# Changelog

All notable changes to `io.github.machadoah.omarchy-plugin-pr-aias` (repository
`omarchy-plugin-pr-aias`).

## [0.5.3] - 2026-01-02

### Security

- Bounded subprocess capture for `gh` and `git`: `run_bounded` streams stdout
  and stderr through non-blocking pipes with hard byte caps (`8 MiB` stdout,
  `256 KiB` stderr), kills the process as soon as a cap is exceeded and never
  buffers the full response first. `run_gh`, `run_action` and `run_git` use it
  (replacing unbounded `subprocess.run(capture_output=True)`); returns
  `api_error` / `action_failed` with a "too large" message and preserves
  timeouts and 304 handling.

### Tests

- Helper test fakes oversized GraphQL stdout (9 MiB) and stderr (300 KiB) and
  verifies both are rejected quickly with bounded-capture errors.

## [0.5.2] - 2026-01-01

### Added

- Settings toggle **Show authored issues** (`showAuthoredIssues`, default on)
  to show/hide the **Your issues** section.
- Authored issues are always grouped by organization and each org header is
  collapsible: click the header or select it with `j/k` and press Enter; the
  collapsed state is kept while the panel is open. Group headers show a
  disclosure indicator and their issue count.

### Tests

- Model coverage for collapsible issue groups/navIds; QML flow verifies
  collapsing/expanding an issue org group and toggling `showAuthoredIssues`.

## [0.5.1] - 2026-01-01

### Added

- **Your issues** section: open GitHub issues authored by you
  (`is:issue is:open author:@me`) are now fetched with the list, shown in a
  dedicated **Your issues** / **Suas issues** section, respect owner/search/
  focus/hidden filters and open the existing issue detail view with
  comment/close/label/assignee actions. The demo includes an authored issue and
  `issue-detail` demo data for it.

### Tests

- Helper coverage for `authoredIssues` search parsing; Model test for issue
  normalization/buildRows; QML flow verifies the demo authored-issues row.

## [0.5.0] - 2026-01-01

### Removed

- Removed all GitLab / `glab` support, settings, helper commands, API
  integration, UI actions, i18n strings, docs and tests. PRaias is now
  GitHub-only, using the existing `gh` login (including GitHub Enterprise and
  multiple accounts).

### Changed

- Simplified account identity to GitHub hosts/accounts only; removed the
  `platform` setting and `--platform` helper flag.
- Refreshed the marketplace preview and documentation for the GitHub-only
  plugin; test suite is now 86 tests (44 helper, 34 model, 8 static) plus 176
  QML checks.


## [0.4.9] - 2026-01-01

### Changed

- Marketplace readiness: added a beta status notice and badge to both READMEs
  and the manifest description, refreshed the demo screenshots
  (`assets/panel.png`, `detail.png`, `filter.png` and new `thread.png`) at
  881x908, removed references to gitignored local planning docs, updated test
  counts to 92 tests + 176 QML checks, and fixed the documented demo CLI
  example argument order.
- `tests/run_qml.sh` now uses `${TMPDIR:-/tmp}` instead of a hard-coded temp
  directory, so the suite runs cleanly outside this machine.

## [0.4.8] - 2026-01-01

### Changed

- Demo mode now serves realistic TypeScript patches for the default threaded
  files (`src/checkout/validation.ts` and `src/checkout/address.ts`) with the
  hunk centered on the actual commented line, so the full thread overlay shows
  coherent code context and comments in demos and screenshots.

## [0.4.7] - 2026-01-01

### Fixed

- Aligned the review-thread eye button with **Resolve** and **Reply**: the
  icon button now uses the same icon/font size as the text actions, so the
  thread action row shares one height instead of the eye button standing taller.

## [0.4.6] - 2026-01-01

### Added

- **Full review thread view**: the review threads section now has an eye button
  (and `v` in the PR detail) that opens a modal overlay with the code context
  around the commented line and every comment in full (author, timestamp and
  wrapped body; up to 50 comments, 2000 chars each). The overlay offers
  Resolve/Reopen, Reply, Open, Copy link and Refresh actions, plus `r` refresh,
  `s` resolve/reopen, `y` reply, `o` open, `c` copy and `v`/`Esc` close. Works on
  GitHub and demo mode.
- New helper command `thread-detail --repo --number --thread-id` returning the
  thread metadata, all comments and a bounded diff hunk around its line; new
  `parseThreadDetail` model parser. The demo threaded PR now includes a
  two-comment conversation.

### Tests

- Helper coverage for GitHub and demo thread detail (long bodies,
  hunk context, validation, not-found); model parser test; QML flow checks the
  eye button, overlay, comment cards, code context and `v`/`s`/Esc shortcuts.

## [0.4.5] - 2026-01-01

### Fixed

- Clipboard copy (`Agent report` and `copy`/`copy-ref`) no longer hangs for 5s
  and fails with `wl-copy timed out`: `wl-copy` forks a background selection
  owner that kept captured stdout/stderr pipes open, so `subprocess.run(...,
  capture_output=True)` waited until timeout. The helper now runs `wl-copy`
  with stdin pipe and stdout/stderr connected to `/dev/null`, so copies return
  immediately; a real timeout is reported as `action_failed` instead of a
  misleading GitHub timeout error.

## [0.4.4] - 2026-01-01

### Changed

- `i` is back to **Agent report** (`Relatório para agente`): it generates the
  sanitized Markdown/JSON report and copies it to the clipboard, without
  launching an agent automatically. `agent-report --launch` remains available
  for explicit CLI use.
- Toast messages now render in a fixed overlay above the scrollable content,
  so "copied to clipboard" and other notices are visible even when the detail
  view is scrolled down.

## [0.4.3] - 2026-01-01

### Added

- **Ask agent** (`i` / **Perguntar ao agente**) now launches the default
  Omarchy coding agent with the bounded sanitized report via
  `omarchy agent prompt` (the agent configured with `omarchy default agent`)
  and still copies the report to the clipboard. The helper gains
  `agent-report --launch`; the panel closes after launching and reports errors
  with a toast.

### Tests

- Helper test fakes `omarchy-agent-prompt` and verifies the sanitized report is
  passed as the prompt argument; static source check covers `--launch`.

## [0.4.2] - 2026-01-01

### Changed

- Clarified the detail footer shortcut label from `s thread` to
  `s resolve/reopen thread` (and localized equivalents), matching the thread
  hint `s resolver/reabrir` so there is no doubt both refer to the same action.

## [0.4.1] - 2026-01-01

### Fixed

- GitHub notifications conditional requests (`gh api --include` with
  `If-None-Match`): real `gh` exits non-zero with `HTTP 304` and still prints
  the 304 headers; the helper now treats that as a valid Not Modified response
  instead of surfacing "Inbox: request to GitHub failed". Cached notifications
  are preserved and no API budget is consumed.

## [0.4.0] - 2026-01-01

### Added

- **Deeper GitHub features**: action detail overlay with jobs/log links and
  confirm-first rerun of failed jobs; alert overlay with dismiss/reopen
  (Dependabot/code scanning/secret scanning); issue timeline/stateReason,
  bounded comment capacity and repo label/assignee pickers; interactive
  contribution heatmap, day selection, repository filter and release/commit
  links in insights; notifications up to 100/page, Release/Discussion/
  CheckSuite subjects with safe fallback, inbox reason/type filters in the
  filter menu and bulk mute (`b`).
- Agent report includes review details; read-only MCP adds `list_issues`,
  `get_actions`, `get_alerts` and `get_insights` with sanitized bounded output.

### Tests

- 90 tests (48 helper, 34 model, 8 static) and 162 QML offscreen checks.

## [0.3.4] - 2026-12-31

### Added

- Selectable demo scenarios via `demoScenario` setting / `--demo-scenario`
  (and `OMARCHY_PRS_DEMO_SCENARIO`): `default`, `large-pr` (50 visible files,
  137 total, 12 threads, 8-hunk 360-line diff with Unicode paths), `large-inbox`
  (30 notifications, 15 mentions, 15 assigned issues, 20 recent), `enterprise`
  (GitHub Enterprise host, multiple GitHub accounts, rewritten URLs) and
  `stress` (60 PRs, 40 reviews, large PR, large inbox, 12 actions, 20 alerts,
  6 repos, 8-week contribution heatmap). Demo mode settings can switch the
  scenario live.
- Project-local skill `.agents/skills/update-projects-site/SKILL.md` requiring
  the machadoah.github.io `/projects` showcase to be updated after any
  feature/UI/branding/release change.

### Tests

- Demo scenario contract coverage (large-pr, large-inbox, enterprise, stress)
  and QML check for the in-panel scenario setting: 84 tests + 145 QML checks.

## [0.3.3] - 2026-12-31

### Added

- Multi-line inline comments in the file diff overlay: extend the selection
  with `J`/`K` or `Shift+click` (same-side diff lines), the composer shows the
  line range and sends `start_line`/`start_side` with `line`/`side` to GitHub.
  Single-line comments keep the existing flow; mixed-side ranges resolve to the
  selected side and invalid ranges show a clear message.

### Tests

- Helper assertions for `start_line`/`start_side` and invalid ranges; QML flow
  extended to 144 checks for range selection and multi-line composer.

## [0.3.2] - 2026-12-31

### Fixed

- File diff and inline comment paths now accept Unicode/accents, spaces and
  other valid Git paths (for example `03 - Fundação/01 - Entendendo a primeira
  linha/main.go`) while still rejecting traversal (`..`), absolute paths,
  backslashes and control/bidi characters.

## [0.3.1] - 2026-12-31

### Added

- File diff overlay: clicking a file in the detail view (or `I` / **View
  changes**) opens a dedicated window with the file patch, old/new line
  numbers and add/delete coloring; select a line (`j/k` or click) and press
  `Enter`/`I` or double-click to post a line-anchored inline comment. Helper
  command `file-diff` fetches GitHub PR file patches
  with validation, line limits and demo fixtures; Model `parseFileDiff`
  normalizes the lines.

### Tests

- Helper file-diff contract coverage, Model diff parsing tests and offscreen
  QML flow extended to 142 checks (83 tests total).

## [0.3.0] - 2026-12-31

### Fixed

- Header no longer overlaps: the title/updated block and action row are
  separate rows, actions use internal width with a compact external gap, all
  header/detail/issue buttons share equal heights per row, and the header
  heading is **PRaias** in every locale.
- Detail `l` now opens the local checkout: `PanelKeyCatcher` maps plain
  `l`/Right to a horizontal move, so the detail view handles `dx > 0` as
  `local-open` instead of swallowing the key.

### Changed

- Plugin id is now `io.github.machadoah.omarchy-plugin-pr-aias` (matches the
  repository name).

### Added

- P3 top-1 release: consistent **PRaias** branding in manifest/READMEs/panel/
  notifications; refreshed demo screenshots (`assets/panel.png`,
  `detail.png`, `filter.png`); cached on-demand `extras` command adding an
  **Actions** section (workflow runs, open URL, confirm-first rerun/cancel),
  **Security alerts** section (Dependabot/code-scanning/secret-scanning by
  severity) and a `v` insights card with recent repositories, latest release/
  commit and a 14-day contribution heatmap.
- Inline review comments anchored to file/line/head commit (`I` in detail),
  review details list, dismiss-review and approve-with-comment flows, with
  helper validation and demo blocking.
- Issue detail view with confirm-first comment, close/reopen and label/
  assignee add/remove actions; enriched inbox display/filters (`y` reason,
  `t` type, `reason:`/`type:` search tokens) and notification mute/
  unsubscribe (`U`) with confirmation and local undo.
- Offscreen QML flow expanded to 136 checks covering detail/review/cycle,
  inline/dismiss/approve composers, issue detail/actions, inbox filters/undo,
  actions/alerts/insights, docket and layout/accessibility invariants.
- Inline review actions in the PR detail: **Comment** (`C`) and **Request
  changes** (`R`) with a composer (comment body required, request-changes body
  optional, validated and capped at 2000 chars); only shown on other people's
  PRs and blocked in demo mode.
- Helper commands `comment` and `request-changes` (`gh pr review`; no shell;
  control characters rejected).
- Detail files summary (`files` + `totalFiles` + `filesTruncated`, up to 50
  files from the first 100) and separate discussion vs inline comment counts
  (`inlineComments`, `inlineThreads`, `inlinePartial`) rendered in the panel.
- Auto-scroll to the composer and confirmation strip in long detail views.
- Merge queue/auto-merge support: merge confirmation toggles auto-merge (`t`)
  and delete branch (`d`), helper falls back to queueing when GitHub requires a
  merge queue (`--auto` and retry without merge method), detail shows queue
  position and auto-merge state.
- PR lifecycle actions: reopen closed PRs, mark ready / convert to draft and
  edit title/description through validated composers (`T`/`B`, multiline
  description with `Ctrl+Enter`).
- Labels, assignees and requested reviewers management (`E`): detail shows
  assignees and a composer to add/remove labels, assignees and reviewer
  requests with dedicated remove confirmation; helper `edit` supports
  `--add/remove-label/--add/remove-assignee/--add/remove-reviewer` with label
  and login validation, item caps and demo blocking; review requests include
  removable refs (`reviewRequestRefs`, `org/slug` for teams).
- Review threads in the detail: list open/resolved threads with file:line,
  author, state, comment count and preview; select with `j/k` or click,
  resolve/reopen (`s`) with confirmation and reply (`y`) through a multiline
  composer. Helper mutations `resolve-thread`, `unresolve-thread` and
  `reply-thread` (`resolveReviewThread`, `unresolveReviewThread`,
  `addPullRequestReviewThreadReply`) validate thread IDs and body limits, are
  blocked in demo mode, and errors reload the detail (rollback).
- Detail `reviewThreads` now returns `threads` (bounded to 50, open first),
  `openThreads` and `threadsTruncated` (partial marker); comments are capped at
  3 entries and 300 chars each.
- Inbox sections: unread GitHub **notifications** (conditional REST request
  with stored `If-None-Match`/ETag; 304 reuses cached notifications; errors/rate
  limits degrade with `inbox.warning`), **mentions** and **assigned issues**
  (GraphQL searches), each bounded to 30 items, normalized/validated and hidden
  when empty. Panel sections have counters and respect owner filter, focus
  mode, hidden rules, search, sort and grouping; inbox items open/copy valid
  issue or PR URLs; private notification flag is preserved and demo mode has a
  fictional inbox.
- Mark inbox notifications read: `m` marks the selected notification read
  after confirmation, `M` marks all unread notifications read after
  confirmation; helper commands `mark-read`/`mark-all-read` require `--confirm`
  and call `PATCH /notifications/threads/{id}` / `PUT /notifications` without a
  shell. A short local undo (`u` or clicking the toast) restores the removed
  notification(s) via per-account `inbox-<login>.json` state (30s local
  restore window) without another mutation; the bar badge/tooltip and section
  counters update immediately, and switching accounts never inherits cache,
  state or undo entries.
- Recent merged/closed section (`is:pr is:closed involves:@me`): helper keeps up
  to 20 items, the model applies a fixed documented 72h window and shows at
  most 10, sorted by latest merged/closed/updated time; respects owner filter,
  focus/hidden rules, search and grouping; recent rows open/copy the PR URL.
- Optional daily summary ("Today: X merged · Y closed") in the footer and bar
  tooltip, bucketed by local timezone day; it never changes the bar badge or
  active state and recent items do not pollute the PR counts.
- Conditional REST cache per account now stores both **ETag** and
  **Last-Modified** validators and sends `If-None-Match` / `If-Modified-Since`
  on notifications requests. A `304 Not Modified` reuses cached notifications
  (`inbox.notModified`), costs no rate-limit budget and fires no events; `200`
  refreshes both validators; cache/state files stay private (`600`).
- Multi-account and GitHub Enterprise support: new `host` (HTTPS hostname,
  no scheme/path/port) and `account` settings; account/host selector button in
  the panel header cycles authenticated identities from
  `gh auth status --json hosts` and persists the choice. GraphQL/REST calls
  pass `--hostname`, PR actions use `--repo HOST/OWNER/REPO`, and URLs/check
  links/notifications/open/copy are validated per host. Caches, event state,
  policies and inbox undo state are keyed by host+account (`<login>` on
  github.com, `<host>_<login>` on Enterprise), and selecting another account
  on the same host switches `gh`'s active account via `gh auth switch` (no
  token is read or stored). Demo mode stays on github.com.
- Docket-style prioritization: review requests show waiting age and an
  `overdue` marker against the new `docketDueHours` setting (default 24h);
  authored PRs are labelled as waiting on others; new `clock` sort orders by
  oldest created; the footer shows overdue/snoozed counts without changing the
  bar badge or active state. `z` snoozes/drains the selected PR until its
  `updatedAt` or head SHA changes, `Z` restores all snoozed PRs; helper
  commands `docket-drain`/`docket-undrain` persist per-account state in
  `docket-<key>.json`, filter cached and fresh lists, prune
  the drain when the PR changes and compute events on the filtered list.
- Local workflow: new `localRoot` (default `~/Projects`) and `localEditor`
  (default `omarchy-launch-editor`) settings; detail detects a matching local
  git checkout by parsing `.git/config` remote URLs for the selected host/repo
  and shows clean/dirty state. Detail adds **Copy ref**
  (`g`, copies `owner/repo#number`), **Open local** (`l`), **Checkout branch**
  (`L`) and **Create worktree** (`w`, branch `pr-<number>` under
  `<root>/<repo>-pr-<number>`), each behind confirmation; helper commands
  `copy-ref`, `local-open`, `local-checkout` validate paths/branches/editor,
  require `--confirm`, never use a shell, refuse to touch dirty checkouts for
  branch checkout and never run reset/`--force`; editor launches via argv with
  the directory only. `localRoot` accepts a colon-separated list of directories:
  checkouts are detected across all of them and worktrees are created in the
  first.
- **Ask agent** report (`i` in detail / button; new `agentReportFormat`
  setting): helper `agent-report` builds a bounded Markdown or JSON report
  (`untrusted: true`, notice, schema `omarchy-prs-agent-report/v1`) from the PR
  detail, HTML-escaping and defanging all repository text/URLs, escaping
  Markdown, stripping control/bidi characters and capping description, files,
  checks, labels and threads; `--copy` copies it via `wl-copy`.
- Optional local **read-only MCP server** (`mcp-server`, off by default via
  `mcpEnabled: false` plus `--enable`/`OMARCHY_PRS_MCP_ENABLED=1` and its own
  validated local token `--token`/`OMARCHY_PRS_MCP_TOKEN`, never gh
  tokens): stdio newline-delimited JSON-RPC exposing only `list_prs` and
  `get_pr_report`, both sanitized/bounded; write operations are not exposed.
- Expanded i18n: full Spanish catalog (`i18n/es.json`) alongside English and
  pt-BR, covering `es-MX` through base-language fallback; other Omarchy locales
  safely fall back to English per key. RTL support mirrors the panel
  (`LayoutMirroring.enabled` with `Commons.I18n.rightToLeft`) and swaps
  Back/branch/confirm-hint arrows in right-to-left languages.
- UI/UX polish and accessibility: filter and in-panel settings are opaque
  overlays with a shared click-outside backdrop; filter/settings rows have
  44px targets; in-panel settings (gear or `,`) control refresh interval, bar
  badge, notification toggles, owner filter and pin; `p` or settings pins the
  panel so outside clicks no longer dismiss it (Esc, bar icon and IPC still
  close explicitly). Added QML `Accessible.role`/`Accessible.name` metadata,
  refined empty states with clear-search/clear-filter actions, and an
  offscreen Quickshell QML flow test (`tests/qml`, 38 checks) covering
  open/close, keyboard filter, click-outside, settings, pin, detail and
  merge/close confirmations with demo data only.
- 83 tests (43 helper, 32 model, 8 static source/i18n/manifest) plus the
  offscreen QML flow suite (142 checks); catalog parity covers en, pt-BR and es.

## [0.2.0] - 2026-12-30

### Added

- Live search in the panel (`/`) by title, `owner/repo`, `#number` and author,
  with multi-token matching, clear button and specific empty state.
- Persistent owner filter (`filterOwner`) that drives the bar count, tooltip,
  notifications and panel lists, plus focus mode (`focusMode`, `focusOwners`)
  for multiple owners/repos with negative rules and the hidden/muted rules
  (`hidden`) with explicit `!owner/repo` exceptions.
- Filter menu focus controls: focus-mode toggle and multi-select owner
  checkboxes; `F` toggles focus mode.
- Sorting modes: status, date created, recently updated and oldest (`s`);
  grouping by owner, repository or none (`g`); both persisted in `shell.json`.
- Custom GitHub search queries (`authoredQuery`, `reviewQuery`) with validation,
  defaults (`archived:false`, `sort:updated-desc`), cache-key invalidation and
  fallback warning.
- Pagination beyond 100 PRs up to 300 per section, with page deduplication and
  partial results on later-page errors (without poisoning cache/state/events).
- Resilient API use: exponential backoff, `Retry-After`/`X-RateLimit-Reset`
  handling, `/rate_limit`-style budget from headers and GraphQL, stale cache
  served during pauses with retry countdown, per-account cache/state/policy
  files, legacy cache cleanup.
- Visible API budget and rich error states in the panel (`API remaining/limit ·
  resets HH:mm`, partial/stale warnings, retry countdown).
- Demo mode (`demoMode` setting, `--demo` flag, `OMARCHY_PRS_DEMO=1`) with
  rich fictional PRs (failing/running/passing/draft/conflict/private/multiple
  owners), all actions blocked and zero `gh`/cache side effects.
- README screenshots (`assets/panel.png`, `assets/detail.png`,
  `assets/filter.png`), English `README.md` and Portuguese `README.pt-BR.md`.
- GitHub Actions test workflow, CHANGELOG and first tagged release.

### Changed

- Repository renamed to `omarchy-plugin-pr-aias`; install/update/homepage links
  updated.
- Notification filtering follows the active owner/focus/hidden scope.
- Manifest schema grew with `sortBy`, `groupBy`, `focusMode`, `focusOwners`,
  `hidden`, `demoMode`, `authoredQuery`, `reviewQuery`, `filterOwner` and
  `maxItems` up to 300.

### Tests

- 44 tests: 19 helper contract tests, 19 model tests and 6 static
  source/i18n/manifest checks.

## [0.1.0] - 2026-12-29

### Added

- Initial bar widget and panel: authored PRs and review requests with checks,
  review decision and age.
- Persistent owner filter with global bar/tooltip/notification state.
- On-demand detail view: description, branches, files/lines, merge state,
  named checks, reviewers, labels and head commit.
- Confirm-first actions: open, copy link, approve, merge (`--match-head-commit`,
  repository-allowed methods, no `--admin`) and close with optional branch
  deletion.
- Transition desktop notifications with private-PR redaction and deduplication.
- `gh` CLI authentication, Python helper, private cache, en/pt-BR i18n, tests
  and `omarchy plugin validate` support.
