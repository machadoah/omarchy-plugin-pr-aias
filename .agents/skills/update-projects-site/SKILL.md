---
name: update-projects-site
description: >
  Update the PRaias showcase on machadoah.github.io/projects whenever this
  plugin changes features, CLI/helper behavior, UI/UX, screenshots, branding,
  version, tests/demo mode, or limitations. Use after any user-facing change
  or release in omarchy-plugin-pr-aias; triggers: update site, update
  /projects, machadoah.github.io, project page, showcase, feature docs.
---

# Update machadoah.github.io/projects for PRaias

This repository is the **PRaias** Omarchy plugin
(`io.github.machadoah.omarchy-plugin-pr-aias`). Its public showcase lives in
the sibling site repository:

```text
~/Projects/machadoah.github.io
```

## When to use

Run this workflow after **any** change that a user can notice:

- new/removed/renamed feature, keybinding, setting, helper command or action;
- UI/UX/layout/branding/screenshot change (for example header, buttons, diff
  overlay, inline comments, issue detail, insights card);
- GitLab/GitHub parity or limitation change;
- demo mode/demo scenarios, test count or release/version bump;
- README/CHANGELOG feature or security model update.

Do not wait for a separate request: the plugin change is not done until the
site project page reflects it.

## Files to update in `~/Projects/machadoah.github.io`

Read `AGENTS.md` in the site repo first and follow its hard rules (trilingual
PT/EN/ES parity, English code identifiers, design system, `npm run build`).

1. `src/data/project-details.ts` — update all three entries with
   `slug: "omarchy-plugin-pr-aias"`:
   - `displayName` must be **PRaias**;
   - `tagline`, `overview`, `features`, `usage`, `faq` and any limitation copy;
   - keep PT, EN and ES parallel and in the same feature order.
2. `src/data/projects.ts` — update the card summary in `projects`,
   `projectsEn` and `projectsEs` if the one-line pitch changed.
3. `src/pages/llms.txt.ts` — update the PRaias link description in PT/EN/ES.
4. `public/projects/omarchy-plugin-pr-aias.md` — keep the Portuguese Markdown
   mirror current (features, install, requirements, demo scenarios, links).
5. `public/projects.md` — update the short project summary if changed.
6. If the site gains project screenshots/assets, add them under
   `public/` with stable paths and reference them from the project entry; do
   not link to local filesystem paths.

## Source of truth in this repository

Before editing the site, read the current state here:

- `README.md` / `README.pt-BR.md` — user-facing features, keys, settings;
- `CHANGELOG.md` — latest release/version and exact feature list;
- `manifest.json` — version, defaults and schema;
- `assets/panel.png`, `assets/detail.png`, `assets/filter.png` — current UI;
- `TASKS.md` / `CHALLENGE.md` — scope and intentional limitations;
- `i18n/*.json` — canonical labels/feature wording.

If a release has a version bump, mention the current version in the site
overview or changelog-like copy when it helps users; keep the site concise and
factual (no claims that are not implemented).

## Required QA

From `~/Projects/machadoah.github.io`:

```bash
npm run build
```

Verify:

- the build passes with 0 errors;
- `/projects/omarchy-plugin-pr-aias/`, `/en/projects/omarchy-plugin-pr-aias/`
  and `/es/projects/omarchy-plugin-pr-aias/` render with the updated copy;
- PT/EN/ES entries keep the same slug and feature parity;
- no unrelated projects or design tokens were changed.

Then commit and push the site repo (and the plugin repo if not already done):

```bash
git -C ~/Projects/machadoah.github.io status --short
git -C ~/Projects/machadoah.github.io add <changed files>
git -C ~/Projects/machadoah.github.io commit -m "Sync PRaias showcase with <version/feature>"
git -C ~/Projects/machadoah.github.io push
```

Report the site commit/URL (`https://machadoah.github.io/projects/omarchy-plugin-pr-aias/`)
in the final response.
