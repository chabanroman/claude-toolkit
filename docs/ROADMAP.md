# Roadmap

Planned toolkit work, in the order it should be done. Each item: why, status, what "done" means.
When an item ships: remove it here and add a bullet under `## Unreleased` in [CHANGELOG.md](../CHANGELOG.md).
Items marked **per project** are done in that product's repo, not here.

## 1. Enforce the hard git rules with hooks and permissions

**Why:** "never commit to main / never force-push / no AI mention" lives only as prose in `CLAUDE.md`. The only technical guard is `hooks/commit-msg`, which strips trailers after the fact, and the toolkit sets only `attribution` and `model` in `settings.json`.
**Status:** planned

**Acceptance:**
- A PreToolUse hook (`hooks/pre-tool-use-git-guard.sh`, bash 3.2, `jq` only) denies, using the deny JSON from https://code.claude.com/docs/en/hooks.md:
  - `git push --force` / `-f` / `--force-with-lease`;
  - a push to exactly `main`, `master`, `dev` or `develop`, including `HEAD:main` refspecs;
  - `git commit` while on one of those branches;
  - destructive git (`reset --hard`, `clean -f`, `checkout -- .`, `branch -D`) unless the caller clearly owns the work.
- **Branch checks match exact names, in the hook.** `Bash(git push origin dev*)`-style prefix rules in `deny` would also block `dev-tools-fix` or `main-menu-fix`, so `permissions.deny` keeps only the force-push patterns plus `Read(./.env)` and `Read(./.env.*)`.
- **Attribution check matches trailers only:** `Co-Authored-By: Claude`, `Claude-Session:`, "Generated with Claude Code", 🤖. Not the bare word "Claude", which legitimately appears in toolkit commit messages.
- `toolkit-sync` keeps working: it commits to `main` inside a script, which the hook doesn't see (it only sees `bin/toolkit-sync "…"`). Document that as intended.
- A PostToolUse formatter/linter runs only what the project itself configures (its formatter in `package.json` / `Makefile` / `pyproject.toml`); it never installs or invents one, and does nothing in a repo without one.
- `install.sh` links the hook into `~/.claude/hooks/` and merges `deny` entries and the hook registration into `settings.json`. It appends only what is missing, never drops existing allow/deny rules, backs up first, and stays idempotent. It does this in `--cloud` too.
- `hooks/commit-msg` and `claude-hook-enable` keep working unchanged; docs say `CLAUDE.md` stays the rule and the hooks are the safety net.
- The hand-over lists example commands that are blocked and allowed.

## 2. `/pickup` finishes autonomous work, ready for `/ship`; `/project-init` flags a missing `REVIEW.md`

**Why:** `/pickup` step 6 only prepares PR text. Repos with `Git policy: autonomous` could have CI and review comments watched by `/ship`.
**Status:** planned

**Acceptance:**
- **`/ship` (and `/steward`) can only be started by a line the user types; Claude can't call them.** So, for `autonomous` in a local session (not `CLAUDE_CODE_REMOTE=true`), after a green gate `/pickup` commits, pushes the work branch and opens the PR with `gh pr create` as today. Its last line then says: "Type `/ship` to review and watch CI and comments."
- `hand-over` and `ask` are no more autonomous than today. Cloud sessions keep today's rule (push the work branch, give the PR link).
- Step 7 (ask once before posting to Linear / moving to In Review) stays. Claude never merges.
- `/project-init` "still missing" lists a repo without a root `REVIEW.md` (read by `/code-review` and `/ship`).
- `CLAUDE.md` Git policy table, the `MCP.md` GitHub row (`gh` is needed for autonomous PRs, not "optional") and both usage guides are updated.
- Check the minimum Claude Code and `gh` versions against https://code.claude.com/docs/en/ship-command.md before writing them down.

## 3. `wt`: background sessions and `.worktreeinclude`, same branch naming

**Why:** Claude Code now has `.worktreeinclude` and background sessions. A blind switch to `claude --worktree` would name branches `worktree-<name>` under `.claude/worktrees/`, breaking `<ticket-id>-<slug>`.
**Status:** planned

**Acceptance:**
- Usage, path (`../<repo>-wt/<ticket>[-slug]`), branch name and the default (Remote Control + `/pickup`) don't change. A comment in `bin/wt` says why it keeps `git worktree add`.
- New `wt --bg <TICKET> [slug]` starts the same session in the background. Verify the real flag in https://code.claude.com/docs/en/agent-view.md first; don't guess it.
- If the repo has a root `.worktreeinclude`, copy what it matches, e.g. with `git ls-files --others --ignored --exclude-from=.worktreeinclude`, so no pattern parsing in bash. Keep copying `.env`, `.env.local` and `.claude/settings.local.json` as the fallback.
- bash 3.2, no new dependencies; `wt-clean` unchanged. README, MOBILE.md and both usage guides are updated.

## 4. Isolation template also blocks MCP skills

**Why:** since Claude Code 2.1.331 an MCP server can also serve skills. The `MCP.md` "second Linear workspace" template denies only `mcp__claude_ai_Linear__*` (tools).
**Status:** planned

**Acceptance:**
- The template denies the bare server name (`mcp__claude_ai_Linear`, and `mcp__figma` where Figma is isolated) plus the old `__*` pattern. Check the syntax at https://code.claude.com/docs/en/mcp.md first.
- `/project-init` reports a deny list without the bare name. It shows a snippet and asks; it never rewrites `settings.json` silently.

## 5. Check Context7 in a cloud session

**Why:** `install.sh --cloud` adds Context7 on the VM, but the docs don't say whether the `claude` CLI is available in the setup script, or whether a server added there is picked up by the session.
**Status:** planned

**Acceptance:**
- In a new cloud session, `/mcp` shows `context7`.
- If it doesn't, the setup-script log tells why ("claude CLI not found…"), and README / MCP.md name the project's `.mcp.json` (via `/project-init`) as the way to get it.

## 6. Playwright plugin for cloud e2e

**Why:** in a cloud session there is no Chrome for `browser-verify`, so UI changes there go unchecked. A Playwright plugin could run end-to-end checks on the VM.
**Status:** planned, **only if the cloud environment can run `npx`** (and a headless browser)

**Acceptance:**
- First check that a cloud session can run `npx playwright` (in the setup script or a session).
- If it can: add it for cloud sessions on the claude.ai account (claude.ai/customize/plugins) or in a project's `.mcp.json`; not in local `enabledPlugins`, where Chrome already covers it. Update [PLUGINS.md](PLUGINS.md) and the Playwright row in `MCP.md`.
- If it can't: record that in PLUGINS.md under "Deliberately skipped" and drop this item.

## 7. Per-project follow-ups (not in this repo)

**Why:** these files belong to each product, so the toolkit only documents them.
**Status:** planned, one session per repo, after the matching item above ships

**Acceptance:**
- chorus, orbita, parentdesk (school-bell if relevant):
  - a root `REVIEW.md` (after item 2);
  - a root `.worktreeinclude` with at least `.env` and `.env.local` (after item 3);
  - `.claude/settings.json` deny gains `mcp__claude_ai_Linear` and `mcp__figma`, keeping existing rules (after item 4);
  - Context7 in `.mcp.json` via `/project-init`, if wanted.
- Scheduled `/sentry-sweep` / `/slack-scan` runs are set up per product on claude.ai/code/routines (or `/schedule`), with the README setup script in that environment.
