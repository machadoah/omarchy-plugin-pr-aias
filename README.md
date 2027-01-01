# PRaias — Omarchy plugin

[![Tests](https://github.com/machadoah/omarchy-plugin-pr-aias/actions/workflows/test.yml/badge.svg)](https://github.com/machadoah/omarchy-plugin-pr-aias/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Status: beta](https://img.shields.io/badge/status-beta-orange.svg)](https://github.com/machadoah/omarchy-plugin-pr-aias/issues)

> **Beta:** PRaias is under active development (0.4.x). Core flows are covered by
> automated tests, but expect occasional bugs and breaking changes before 1.0.
> Please report issues at <https://github.com/machadoah/omarchy-plugin-pr-aias/issues>.

Your GitHub pull requests and GitLab merge requests in the Omarchy bar: authored
PRs/MRs and review requests with CI/review status, persistent owner filter,
focus/hidden rules, live search, on-demand details and confirm-first merge,
close and approve actions.

Authentication uses the GitHub CLI (`gh`) login you already have. No token is
configured, read, stored or passed as an argument.

![PRaias panel](assets/panel.png)

| Detail and review threads | Filter and focus |
| --- | --- |
| ![PRaias detail](assets/detail.png) | ![Filter menu](assets/filter.png) |

![PRaias full review thread](assets/thread.png)

## What it does

- **Bar widget** with PR icon, configurable badge (`attention`, `failing`,
  `authored`, `none`) and attention color. The bar summary, tooltip and
  notifications follow the active owner/focus/hidden scope.
- **Panel** with two sections — review requests and your open PRs — sortable by
  status, creation date, recently updated or oldest first, and groupable by
  owner, repository or not grouped.
- **Multi-account & GitHub Enterprise**: configure `host` (HTTPS hostname
  without scheme/path/port; default `github.com`) and `account` (empty = active
  `gh` account on that host), or click the account button in the panel header
  to cycle all identities returned by `gh auth status --json hosts` (plus the
  active GitLab account) and persist the choice. Authenticate extra hosts or
  accounts with `gh auth login --hostname <host>`. GraphQL/REST calls target
  the selected host, PR actions use `HOST/OWNER/REPO`, and canonical links,
  check links, notification subjects and `open`/`copy` URLs are validated per
  host. Cache, event state, policy and inbox undo files are isolated per
  host+account.
- **GitLab (optional)**: set `platform` to `gitlab` (or cycle it in the panel
  account selector) with `glab auth login` configured. Lists authored merge
  requests and reviewer requests via `glab api`, summarizes the head pipeline
  and maps pipeline jobs to named checks in the detail view; supports detail
  (description, branches, labels, assignees, reviewers, sha), **merge** (pinned
  to `sha`, optional squash, auto-merge and branch removal), **close**,
  **reopen**, **approve**/revoke approval, **comment**, **edit** title/body/
  labels/assignees/reviewers, draft/ready, review discussions (list, reply,
  resolve/reopen), pending todos as inbox notifications (mark read/undo), recent
  merged/closed MRs, custom extra query parameters (`--authored-query` /
  `--review-query`, e.g. `labels=bug&milestone=v1`), desktop events and multiple
  configured GitLab hosts/accounts discovered from `glab` config. Nested project
  paths are supported. GitLab also lists MR files/diffs, supports single and
  multi-line inline comments, request changes/dismiss/approve with comment,
  issue detail/actions, classified inbox todos (notifications/mentions/
  assigned), pipeline Actions with retry/cancel and insights/vulnerability
  alerts when the token allows it. GitLab has one `glab` token per host;
  multiple hosts/accounts from `glab` config work with isolated caches, while
  switching accounts on the same host returns an explicit limitation. Demo mode
  always uses GitHub.
- **Actions, security alerts and repo insights**: `v` opens an on-demand
  insights card (recent repositories, latest release/commit, filterable list
  and a clickable 14-day contribution heatmap) loaded by a separate cached
  `extras` command, so the normal list refresh is not inflated. The list also
  gets an **Actions** section with recent workflow runs/pipelines (open URL,
  `A` rerun or `x` cancel after confirmation; Enter opens job details with
  per-job log links and rerun-failed) and a **Security alerts** section
  summarizing open Dependabot, code-scanning, secret-scanning and GitLab
  vulnerability findings by severity, with alert detail and confirm-first
  dismiss/reopen on GitHub. Filter/focus/hidden rules and private-repo privacy
  are respected.
- **Inline review**: click a file in the detail view (or press `I` / **View
  changes**) to open a diff overlay with the file patch and line numbers. Select
  a line (`j/k` or click) and press `Enter`/`I` (or double-click) to post a
  line-anchored inline comment on the head commit; select a range with
  `J/K` or `Shift+click` to post a multi-line comment (`start_line`/`line`).
  `Dismiss review` and `Approve with comment` are confirm-first/composer flows.
  Review details list each review author/state/body.
- **Issues and inbox actions**: assigned/mentioned issues open a detail view
  (body, labels, assignees, state reason, recent comments and timeline) with
  confirm-first comment, close/reopen and label/assignee add/remove actions
  using available repo options; works on GitHub and GitLab. Notifications
  expose reason/type/age, include Release/Discussion/CheckSuite subjects with
  safe fallback, paginate up to 100 items and can be filtered with `y`
  (reason), `t` (type), the filter menu or search tokens `reason:`/`type:`;
  `U` mutes/unsubscribes one thread, `b` mutes all with confirmation and the
  same local undo as mark-read.
- **Agent report**: in the detail view press `i` (or **Agent report**) to
  generate a bounded prompt report in Markdown or JSON (`agentReportFormat`)
  with schema `omarchy-prs-agent-report/v1` and an `untrusted` notice and copy
  it to the clipboard; a fixed overlay toast confirms it was copied. (The
  helper also supports `agent-report --launch` to open the default Omarchy
  agent via `omarchy agent prompt` when called explicitly.) Repository text is
  treated as untrusted data: HTML is escaped, Markdown syntax escaped, URLs
  defanged (`hxxps://`), control/bidi characters stripped, and description/
  files/checks/labels/threads are capped so no clickable links or
  instructions leak into the prompt.
- **Optional read-only MCP server**: `bin/prs-helper mcp-server` is off by
  default (`mcpEnabled` setting is `false`; it also requires `--enable` or
  `OMARCHY_PRS_MCP_ENABLED=1`) and requires its own local token
  (`--token`/`OMARCHY_PRS_MCP_TOKEN`, 16–200 chars, never the `gh`/`glab`
  token). It speaks newline-delimited JSON-RPC over stdio and exposes only
  read-only `list_prs`, `get_pr_report`, `list_issues`, `get_actions`, `get_alerts` and `get_insights` tools returning bounded, sanitized
  untrusted-data payloads; no merge/close/approve/comment/edit/write tool is
  exposed. Example:
  `OMARCHY_PRS_MCP_ENABLED=1 OMARCHY_PRS_MCP_TOKEN='your-local-token-1234' bin/prs-helper mcp-server`.
- **Local workflow (optional)**: configure `localRoot` (default `~/Projects`)
  and `localEditor` (default `omarchy-launch-editor`, a command name on PATH
  or absolute executable without arguments). The detail view scans
  `localRoot` for an existing git checkout whose `origin` remote matches the
  PR's host/repo and shows its path plus clean/dirty state. Detail actions
  (all confirmed first): copy `owner/repo#number` (`g`), open the local
  checkout in the editor (`l`), fetch + checkout the PR branch (`L`, refused
  when the checkout is dirty — never reset/forced), or create a worktree at
  `<root>/<repo>-pr-<number>` on branch `pr-<number>` (`w`). Git and the editor
  run by argv without a shell; paths must stay inside `localRoot` and branches
  are validated. No auto-clone: clone the repository under `localRoot` once.
- **Docket prioritization**: separate "Waiting for your review" (waiting on
  you) from "Your pull requests (waiting on others)", show `waiting <age>` and
  an `overdue` marker on review requests past `docketDueHours` (configurable,
  default 24h), and sort by review clock (`clock`). Press `z` to snooze/drain
  the selected PR until its `updatedAt` or head SHA changes, and `Z` to restore
  all snoozed PRs for the account. Snoozed state lives per
  platform/host/account in `docket-<key>.json` and is applied to fresh, cached
  and stale lists; snoozed PRs disappear from sections, bar count and
  notifications, and come back automatically when they change. Overdue/snoozed
  counts appear only in the panel footer, never as extra bar pollution.
- **Persistent owner filter** (`f`): all, `@you` or an organization in your
  PRs. Stored in `shell.json` (`filterOwner`) and applied globally to the bar,
  tooltip and notifications. The filter and settings menus are opaque overlays
  that close on a click anywhere outside them inside the panel; every row has a
  44px target for pointer/touch use.
- **In-panel settings** (gear button or `,`): change refresh interval, bar
  badge mode, notification master/type toggles, owner filter and panel pinning
  without leaving the panel. **Pin panel** (`p` or the settings row) keeps the
  panel open when clicking outside it; `Esc`, the bar icon, IPC or an explicit
  action still closes it.
- **Accessibility and polished empty states**: interactive buttons, filter and
  settings rows and PR cards expose QML `Accessible.role`/`Accessible.name`
  metadata; empty, filtered and search states show a clear icon, centered copy
  and direct **Clear search** / **Clear filter and focus** actions.
- **Focus mode** (`F`) and multi-owner/repo focus (`focusOwners`): restrict the
  panel and global state to selected owners/repos, with `!owner/repo`
  exclusions. Owners can be multi-selected from the filter menu.
- **Hidden/muted owners or repos** (`hidden`): hide an org, a single repo or
  keep an explicit exception visible (`["acme", "!acme/keep"]`) everywhere —
  panel, bar, tooltip and notifications.
- **Live search** (`/`): filters by title, `owner/repo`, `#number` and author
  with multiple tokens; `Enter` applies, `Esc` clears and then closes.
- **Custom GitHub search queries** (`authoredQuery`, `reviewQuery`): override
  the default searches; must contain `is:pr` (missing `archived:false` and
  `sort:updated-desc` are appended). Invalid queries fall back to the default
  with a notice.
- **Detail view** fetched only when opened: description, branches
  (`head → base`), changed files/lines, merge state, named checks
  (failed/running/passed), reviewers, labels, assignees, discussion and inline
  comment counts, open review threads with file:line/author/state/preview, a
  bounded files summary (path, +/−, up to 50 files from the API request) and
  head commit.
- **Confirm-first actions**: open (`o`), copy link (`c`), approve (`a`, only on
  other people's PRs), **comment** (`C`) and **request changes** (`R`) through
  an inline composer (comment body required, request-changes body optional;
  both validated and capped at 2000 chars), merge (`m`, only repository-allowed
  methods, pinned to the displayed head commit with `--match-head-commit`,
  never `--admin`) and close (`x`, optional delete branch `d`). Review actions
  only appear on other people's PRs. The merge confirmation also offers
  **auto-merge** (`t`) and **delete branch**, and a repository that requires a
  merge queue falls back to queueing instead of failing; the detail header
  shows auto-merge/queue state.
- **PR lifecycle**: **reopen** closed PRs, **mark ready** / **convert to draft**
  (plan-dependent on GitHub), and edit **title** (`T`) or **description** (`B`)
  with validation (title ≤256, description ≤2000) and confirmation composer.
- **Review threads**: the detail lists open/resolved threads (bounded to 50,
  open first, with a partial marker when truncated); `j/k` or click selects a
  thread, `s` resolves/reopens it after confirmation and `y` replies through a
  multiline composer (`Ctrl+Enter` submits, body required ≤2000 chars). An eye
  button next to the thread actions (or `v` in the detail) opens the full thread
  overlay with the code context around the commented line and all comments with
  author, timestamp and complete body (`r` refreshes, `s`/`y`/`o`/`c` act,
  `v`/`Esc` close). Helper mutations validate thread IDs, never use shell, are
  blocked in demo mode and errors reload the detail instead of leaving an
  optimistic state.
- **Recently closed / merged**: a section for PRs closed or merged in the last
  **72h** (fixed window documented below; helper keeps up to 20 items, the
  panel shows up to 10 newest) fetched with
  `is:pr is:closed involves:@me archived:false sort:updated-desc`. It respects
  the owner filter, focus/hidden rules, search and grouping; recent items open
  or copy the validated PR URL. When something changed today, the footer and
  bar tooltip show a short daily summary (`Today: X merged · Y closed`, local
  timezone day). Recent items never affect the bar badge, active state or PR
  counts.
- **Labels & people** (`E`): manage labels, assignees and requested reviewers
  from the detail — add a value through the composer (`Enter`), remove an
  existing item after confirmation (`Enter`/`Esc`); labels ≤50 chars, GitHub
  logins or `org/team` validated, up to 20 items per request, helpers use
  `gh pr edit --add/remove-label/--add/remove-assignee/--add/remove-reviewer`
  and the detail refreshes after each change.
- **Inbox**: unread GitHub **notifications** (conditional REST request with
  persisted ETag and Last-Modified sending `If-None-Match`/`If-Modified-Since`;
  304 reuses cached items at no rate-limit cost and fires no events; errors/rate
  limits degrade without breaking the list), **mentions** (`mentions:@me`) and
  **assigned issues** (`is:issue assignee:@me`) in separate sections with
  counters. Sections stay hidden when empty, are bounded to 30 stored items,
  respect the owner filter, focus/hidden rules, search, sort and grouping, and
  render GitHub text as `PlainText`; inbox items open/copy validated GitHub
  issue or PR URLs. Selected notifications can be marked read with `m`, or
  all unread notifications with `M`; both ask for confirmation first, update
  section counters and the bar immediately, and offer a short local undo
  (`u` or click the toast) backed by per-account state. Demo mode includes a
  fictional inbox.
- **Transition notifications**: new review request, CI starting to fail, and
  PR becoming ready to merge. Never replayed on restart; private PRs never
  expose repository, number or title in a notification.
- **Resilient API use**: paginated search up to 300 PRs per section, per-account
  cache/state/backoff policy, exponential backoff, `Retry-After`/
  `X-RateLimit-Reset` handling, stale cache served while paused, partial
  results on later-page errors, and a visible API budget
  (`API remaining/limit · resets HH:mm`).
- **i18n and RTL**: full catalogs in **English**, **Brazilian Portuguese** and
  **Spanish** (`es-MX` falls back to `es`; other Omarchy locales fall back to
  English per string), with plural forms through `Commons.I18n`/`Translations`.
  Numbers and dates use `Commons.I18n.formatNumber`/`formatLocale`. In
  right-to-left languages the layout mirrors via
  `LayoutMirroring.enabled: Commons.I18n.rightToLeft`, and Back, branch and
  confirm-hint arrows are flipped. All GitHub/GitLab text is rendered as
  `PlainText` and URLs/arguments are validated.
- **Demo mode** (`demoMode` setting or helper `--demo`): built-in fictional PRs
  covering failing/running/passing/draft/private/conflict cases, with every
  action blocked and zero GitHub calls — used for previews and screenshots.
  Selectable demo scenarios (`demoScenario` setting or `--demo-scenario`):
  `default`, `large-pr` (large PR with 50 files/137 total, 12 threads, long
  Unicode diff), `large-inbox` (30 notifications, 15 mentions, 15 assigned,
  20 recent), `enterprise` (GitHub Enterprise host + multiple accounts) and
  `stress` (60 PRs + 40 reviews + large PR + large inbox + full Actions/alerts/
  insights).

## Requirements

- Omarchy with shell plugin support (Quickshell / `qs.Ui` / `qs.Commons`).
- [GitHub CLI](https://cli.github.com) signed in: `gh auth login` for GitHub.
- Optional [GitLab CLI](https://gitlab.com/gitlab-org/cli) (`glab`) signed in
  (`glab auth login`, or `glab auth login --hostname <host>`) for GitLab;
  `glab api` must support the `reviewer_username` merge request filter.
- `python3` (standard library only) for the helper; `git` for the optional
  local workflow.
- `wl-copy` (copy link) and `xdg-open` or `omarchy-launch-webapp` (open PRs),
  included with Omarchy.

## Install

```bash
omarchy plugin add https://github.com/machadoah/omarchy-plugin-pr-aias.git --enable
```

Or from a local checkout:

```bash
ln -s "$PWD" ~/.config/omarchy/plugins/io.github.machadoah.omarchy-plugin-pr-aias
omarchy-shell shell rescanPlugins
omarchy bar put io.github.machadoah.omarchy-plugin-pr-aias --section right
```

Update:

```bash
omarchy plugin update io.github.machadoah.omarchy-plugin-pr-aias
```

## Usage

Keyboard in the panel:

| Key | Action |
| --- | --- |
| `j` / `k`, `↑` / `↓` | Move selection |
| `Enter` | Open the selected PR |
| `o` | Open in browser / webapp |
| `c` | Copy link |
| `/` | Live search by title, repo, `#number` or author (`Enter` applies, `Esc` clears/closes) |
| `f` | Open/close the filter and focus menu |
| `,` | Open/close the in-panel settings |
| `p` | Pin/unpin the panel (ignore outside clicks while pinned) |
| `s` | Cycle sort: status → date (created) → recently updated → oldest |
| `g` | Cycle group: owner → repository → off |
| `y` / `t` | Cycle inbox reason / type filters |
| `U` | Mute/unsubscribe the selected notification (confirm) |
| `v` | Toggle repositories/contributions insights card |
| `b` | Mute/unsubscribe all notification threads (confirm) |
| `F` | Toggle focus mode (`focusOwners`) |
| `z` | Snooze/drain the selected PR until it changes (`updatedAt`/head) |
| `Z` | Restore all snoozed PRs for the active account |
| `r` | Refresh now |
| `Esc` | Clear search, close filter, go back from detail or close the panel |

In the detail view: `j/k` selects a review thread, `o` (open link), `c` (copy
link), `g` (copy `owner/repo#number`), `i` (Agent report: copy sanitized report to clipboard),
`I` (open the selected file diff overlay; then `Enter`/`I` comments on the
selected line), `l` (open local checkout), `L` (checkout branch locally), `w` (create
worktree), `a` (approve),
`C` (comment), `R` (request changes), `T` (edit title), `B` (edit description),
`E` (labels & people), `v` (open full thread overlay), `s` (resolve/reopen
selected thread), `y` (reply to selected thread), `m` (merge), `x` (close PR), `d` (toggle delete-branch in the
close/merge confirmation), `t` (toggle auto-merge in the merge confirmation),
`←`/`→` cycle merge method in the confirmation, `Esc` goes back. Comment/request-changes open a composer
(`Enter` submits, `Esc` cancels); comment requires text, request-changes
accepts an optional comment. Edit title uses a single-line field (`Enter`
submits); edit description uses a multiline field (`Ctrl+Enter` submits).
Labels & people switches between Labels/Assignees/Reviewers, adds the typed
value with `Enter` and removes an item after confirmation. Buttons in the
detail also expose reopen (when closed), mark ready / convert to draft, edit
title, edit description and labels & people. When a repository requires a
merge queue, merge falls back to queueing; auto-merge can also be toggled
explicitly.

Right-clicking the bar icon forces a refresh. The filter menu lists owner
filters, a focus-mode toggle and checkboxes to pick focus owners/repos. Click
outside either menu (anywhere in the panel) or press `Esc` to close it; the
settings menu also toggles pinning, notifications, badge and refresh cadence.

## Settings

Stored in the widget entry in `~/.config/omarchy/shell.json` and shown in
Settings > Plugins:

| Key | Default | Description |
| --- | --- | --- |
| `refreshIntervalSec` | `120` | Refresh interval (30–3600 s). |
| `badge` | `attention` | Bar badge: `attention` (failing + review requests + unread notifications), `failing`, `authored` or `none`. |
| `countDrafts` | `false` | Include draft PRs in the bar badge. |
| `showLabel` | `true` | Show the count next to the icon. |
| `notify` | `true` | Enable desktop notifications. |
| `notifyReviewRequests` | `true` | Notify on new review requests. |
| `notifyFailures` | `true` | Notify when CI on your PRs starts failing. |
| `notifyReady` | `true` | Notify when your PR becomes ready to merge. |
| `openLinks` | `browser` | `browser` (xdg-open) or `webapp` (omarchy-launch-webapp). |
| `maxItems` | `50` | Max PRs fetched per section (10–300, paginated in batches of 100). |
| `filterOwner` | `""` | Selected owner filter; empty means all. Updated by the panel. |
| `platform` | `github` | `github` (via `gh`) or `gitlab` (via `glab`). Updated by the panel account selector. |
| `host` | `github.com` | GitHub/GitLab hostname (HTTPS, no scheme/path/port), e.g. `ghe.example.com` or `gitlab.example.com`; GitLab defaults to `gitlab.com`. Authenticate with `gh auth login --hostname <host>` or `glab auth login --hostname <host>` first. |
| `account` | `""` | Login to use on the selected host; empty uses the active `gh` account. Updated by the panel account/host selector. |
| `sortBy` | `status` | `status`, `date`, `updated`, `age` or `clock` (oldest waiting first). Cycle with `s`. |
| `docketDueHours` | `24` | Review requests waiting longer than this many hours (1–720) are marked overdue in the docket view. |
| `groupBy` | `owner` | `owner`, `repo` or `none`. Cycle with `g`. |
| `pinPanel` | `false` | Keep the panel open on outside clicks. Toggle with `p` or in the in-panel settings; Esc/bar/IPC still close it. |
| `focusMode` | `false` | Restrict panel/bar/notifications to `focusOwners`. Empty list is a no-op. |
| `focusOwners` | `[]` | Focus rules: `["acme", "beta/repo", "!acme/secret"]`. |
| `hidden` | `[]` | Hidden everywhere: `["acme", "!acme/keep"]` keeps `acme/keep` visible under a hidden org; `acme/secret` hides one repo. |
| `localRoot` | `~/Projects` | One or more absolute (or `~/...`) directories separated by `:` scanned for matching local git checkouts; PR worktrees are created in the first directory. Symlinks and `..` are rejected. Example: `~/Projects:~/Courses`. |
| `localEditor` | `omarchy-launch-editor` | Editor/agent command launched with the checkout path as its only argument (no shell, no arguments). Use a command on PATH or an absolute executable. |
| `agentReportFormat` | `markdown` | Format copied by **Agent report**: `markdown` or `json`. Reports are bounded and sanitized as untrusted data. |
| `mcpEnabled` | `false` | Documented switch for the optional read-only local MCP server; the server also requires `--enable`/`OMARCHY_PRS_MCP_ENABLED=1` and its own local token. |
| `demoMode` | `false` | Built-in fictional data and actions disabled (no GitHub calls). |
| `authoredQuery` | `""` | Custom GitHub search for authored PRs. Must contain `is:pr`; invalid falls back to default with a warning. |
| `reviewQuery` | `""` | Idem for review requests (`review-requested:@me` default). |

Examples:

```bash
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias hidden '["acme", "!acme/keep"]' --json
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias focusMode true --json
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias focusOwners '["acme", "beta/repo"]' --json
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias authoredQuery "is:pr is:open author:@me label:bug" --json
```

## Demo mode

Set `demoMode` to `true` (or call the helper directly with `--demo` /
`OMARCHY_PRS_DEMO=1`) to use deterministic fictional PRs without touching
GitHub: multiple owners, failing/running/passing/no-check PRs, draft, conflict
and private review requests. Every action (`merge`, `close`, `approve`, `open`,
`copy`) is refused in demo mode and no cache, state or `gh` call is made.

```bash
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias demoMode true --json
bin/prs-helper list --demo --limit 50
bin/prs-helper list --demo --demo-scenario stress --limit 50
bin/prs-helper detail --demo --demo-scenario large-pr --repo acme/web --number 107
bin/prs-helper list --demo --demo-scenario enterprise --limit 10
```

In the panel, demo mode adds a **Demo scenario** row to the in-panel settings
(`demoScenario`) so the scenarios can be switched live.

## How it works

Everything goes through `bin/prs-helper` (Python 3, stdlib), which invokes `gh`
by argv without a shell:

- `list`: one batched GraphQL query fetches authored PRs, review requests,
  mentions, assigned issues and recent closed/merged PRs (with the head
  commit's check rollup for PRs);
  pages of 100 continue until the configured limit, deduplicating by
  `repo#number`. A page error returns the already-collected partial results
  without updating cache, event state or notifications. Custom query flags are
  validated and included in the cache key. Unread notifications are fetched
  with `gh api --include notifications?all=false&per_page=50` using a stored
  `If-None-Match` ETag and `If-Modified-Since` Last-Modified validators stored
  per account (304 reuses cached items, costs no rate-limit budget and fires no
  events; payloads are validated, only issue/PR subjects are kept and private
  flags are preserved), bounded to 30 items per inbox section. Recent
  closed/merged PRs are bounded to 20 stored entries (the panel keeps the 72h
  window / 10 newest).
- `detail`: description, reviewers, individual checks, labels, assignees,
  files summary (bounded to 50 entries from the first 100), discussion/inline
  comment counts, review threads (up to 50 stored from 100 with open count and
  partial flag), requested reviewer refs and repository merge methods, fetched
  only when a PR is opened.
- `merge` / `close` / `approve` / `comment` / `request-changes` / `reopen` /
  `ready` / `edit`: validated, confirm-first, no shell; merge is pinned with
  `--match-head-commit`, supports `--auto` / `--delete-branch` and retries
  without a method when GitHub requires a merge queue; `edit` also manages
  labels, assignees and reviewers with label/login validation and item caps.
- `resolve-thread` / `unresolve-thread` / `reply-thread`: GraphQL mutations
  with validated thread IDs and reply body limits (≤2000 chars, required).
- `thread-detail --repo --number --thread-id`: returns the full review thread
  (metadata, up to 50 comments of ≤2000 chars and diff hunk context around its
  line) for the full thread overlay on GitHub and GitLab.
- `mark-read --thread-id ID --confirm` / `mark-all-read --confirm`:
  `PATCH /notifications/threads/{id}` / `PUT /notifications`, never without
  confirmation; `undo-read --thread-id ID|all` only restores locally from the
  per-account undo snapshot (no GitHub mutation).
- `docket-drain --repo --number --updated-at --head-sha` /
  `docket-undrain --all|--repo --number`: per-account snooze state; `list`
  filters matching PRs and drops the entry when `updatedAt` or `headSha`
  changes.
- `open` / `copy`: launch/copy only URLs validated against the selected host
  and platform (`https://<host>/.../pull/...`, `.../-/merge_requests/...`,
  `.../-/issues/...`).
- `copy-ref`: copy `owner/repo#number` (validated repo/number).
- `agent-report --repo --number --format markdown|json [--copy]`: bounded,
  sanitized untrusted-data report; `--copy` copies via `wl-copy`.
- `mcp-server --enable --token TOKEN` (`--host`/`--account`/`--platform`):
  optional read-only stdio MCP server; disabled unless explicitly enabled and
  given its own validated local token; exposes only `list_prs`, `get_pr_report`, `list_issues`, `get_actions`, `get_alerts` and
  `get_insights` with sanitized bounded payloads.
- `local-open --path --local-root --editor --confirm` /
  `local-checkout --repo --number --branch --mode checkout|worktree
  --local-root --editor --confirm`: validate confirmation, local root, branch,
  path containment and editor command; detect matching checkout via
  `.git/config`; run `git fetch`/`git checkout` or `git worktree add -b pr-N`
  without a shell or force/reset; refuse dirty checkout for branch checkout;
  launch the editor with the directory as its only argument.
- `--platform github|gitlab` (default `github`) and `--host HOST` /
  `--account LOGIN`: every command accepts these identity flags (defaults:
  `github.com` or `gitlab.com`, active account). GitHub GraphQL/REST calls
  receive `--hostname HOST`; PR actions receive `--repo HOST/OWNER/REPO`
  (omitted for github.com to keep existing argv); selecting a non-active
  account on a host runs `gh auth switch --hostname HOST --user LOGIN` first.
  GitLab runs `glab api` with `GITLAB_HOST=HOST`; `user` identifies the active
  account, `merge_requests` lists authored/reviewer MRs, `projects/<encoded>/
  merge_requests/<iid>` + pipeline `/jobs` power detail/checks, and merge/
  close/reopen/approve/comment use the GitLab REST endpoints.

Cache, event state, inbox undo and backoff policy live in
`~/.cache/omarchy-prs/` (directory `700`, files `600`) separated by host and
`gh` account (`cache-<login>.json`, `state-<login>.json`,
`policy-<login>.json`, `inbox-<login>.json` on github.com;
`cache-<host>_<login>.json` and matching `state-`/`policy-`/`inbox-` files on
Enterprise hosts; `cache-gitlab_<host>_<login>.json` and
`policy-gitlab_<host>_<login>.json` for GitLab; snoozed PRs live in
`docket-<key>.json` using the same per-account key, including
`docket-gitlab_<host>_<login>.json`). The account list comes from
`gh auth status --json hosts`; no token is read or stored. A short fresh cache
avoids duplicate requests across monitors. Events are emitted only by the
request that advances the state, so notifications do not repeat.

**Limitations:** `host` must be a hostname (HTTPS is always used; schemes,
paths and ports are rejected). `gh` stores one active account per host, so
switching between accounts on the same host changes the active `gh` account
globally (`gh auth switch`); different hosts stay independent. Notifications
support issue/PR subjects; unsupported subjects are dropped from the inbox
payload. Local workflow requires the repository to be cloned under
one of the `localRoot` directories first (no auto-clone; symlinked checkouts
are skipped; worktrees go under the first directory) and the editor setting
cannot include arguments. GitLab supports one `glab` token per configured host
and discovers extra hosts/accounts from `glab` config; switching between them
uses isolated cache/state files. MRs authored by you, reviewer requests, head
pipeline/job checks, merge/close/reopen/approve/unapprove/comment, title/body/
label/assignee/reviewer edits, draft/ready, review discussions, pending todos
and recent merged/closed MRs are supported; request changes, inline comments
and dismiss-review remain GitHub-only. Demo mode always uses `github.com`.

Failures and rate limits use progressive backoff (1m → 2m → 4m… capped at 15m)
and read `Retry-After`/`X-RateLimit-Reset` from `gh api --include` plus the
GraphQL `rateLimit` field. While paused, the last cache is served as stale with
a countdown and no further calls. The footer shows the API budget
(`API remaining/limit · resets HH:mm`).

## Development

```bash
omarchy plugin validate .
./tests/run.sh
omarchy agent look plugin .
omarchy-shell shell reloadPlugins
```

The suite has 92 unit/integration tests: helper contract tests against fake
`gh`/`glab` binaries on `PATH`, pure model tests in Node, and static
source/i18n/manifest checks. It also runs an offscreen Quickshell QML flow test
(`tests/qml`, 176 checks) that drives the real `PanelKeyCatcher` with demo data
— no real API calls — covering list/filter/settings/pin, detail/review/cycle,
file diff/inline/dismiss/approve composers, full review thread overlay, issue
detail/actions, inbox filters/undo, actions/alerts/insights, docket and
layout/accessibility invariants. CI runs the same `./tests/run.sh` on GitHub
Actions.

```text
manifest.json          id io.github.machadoah.omarchy-plugin-pr-aias, schema and defaults
BarWidget.qml          bar entry (BarIconButton) and panel loader
Panel.qml              panel state, search/filter/focus, detail, confirmations, notifications
Model.js               pure logic (parsing, sorting, grouping, filters/rules, merge rules)
bin/prs-helper         Python helper (gh, pagination, backoff, cache, events, demo)
i18n/                  en.json, pt-BR.json and es.json
assets/                panel/detail/filter/thread screenshots
tests/                 test_helper.py, test_sources.py, model.test.js, run.sh
tests/qml/             offscreen Panel.qml keyboard flow (shell.qml, KeyboardPanel stub)
CHANGELOG.md           release notes
README.pt-BR.md        Portuguese README
```

## Remove

```bash
omarchy plugin remove io.github.machadoah.omarchy-plugin-pr-aias
rm -rf ~/.cache/omarchy-prs
```

## License

MIT. See [LICENSE](LICENSE).
