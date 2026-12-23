# Changelog

## Unreleased
- README opens with a client-facing intro and highlights, and describes the `commit-msg` hook as optional per repo. Examples in the docs and `bin/wt` comments use neutral names (`ABC-123`, `my-app`) instead of a specific project. Added an MIT `LICENSE`.
- `install.sh` sets `ANTHROPIC_DEFAULT_OPUS_MODEL=claude-opus-5-6` and `ANTHROPIC_DEFAULT_SONNET_MODEL=claude-sonnet-5-6` under `env` in `~/.claude/settings.json`: the installed CLI still mapped `opus` / `sonnet` to the 5.5 models, so the main session and every agent on those aliases now run on 5.6 in all projects. Drop the two lines once the CLI maps the aliases there itself.
- Models: the guide now names Opus 5.6 as today's main-session model (`CLAUDE.md`, `docs/USAGE.md`, `docs/USAGE.uk.md`). Agents keep the `opus` / `sonnet` aliases and `install.sh` keeps `"model": "opus"`, so they follow new releases (Opus 5.6, Sonnet 5.6) without edits; no pinned model IDs are left. Agent and skill prompts say "one", "first", "this", "never", "stop" at normal volume instead of in capitals.
- `bin/eval-run`: a judge answer with no JSON line (the judge tried to call a tool it doesn't have) is asked once more, with a note to answer with the JSON line only, so a grading hiccup no longer counts as the agent's failure. The JSON records `judge_attempts`, the usage of both attempts is summed, and a retried judge is printed as a `NOTE`.
- `bin/eval-run` records, per run, the agent's and the judge's wall time (`agent_seconds`, `judge_seconds`) and what `claude -p --output-format json` reports about tokens and cost (`agent_usage`, `judge_usage`: input tokens including cache reads and writes, output tokens, cache reads, cost in USD, turns; `null` for anything not reported, never estimated). The default judge now prints JSON too. The table shows the median time, input and output tokens and cost per case, and the total cost. Older result files still read, with `-` where a figure is missing.
- New `bin/eval-compare [OLD.json NEW.json]`: compares two eval-run result files (by default the two newest in `eval-results/`) case by case: pass rate before and after, median time, tokens and cost, new and gone cases, overall pass rate, and the regressions. It exits 1 when a case lost at least 2 runs' worth of passes.
- `bin/eval-run`: suite options `prompt_suffix` (environment notes appended to every case prompt), `ignore_paths` (files the harness asks for on every task, such as an improvements backlog, kept out of the file count and the judge's diff), `generated_paths` (harness files an allowed script rewrites, no longer reported as agent edits) and `protected_paths` (Edit/Write denied, and a run that changes one fails). `bin/eval-guard` checks a compound command part by part when the other parts only read or filter, so a glob in `grep --include=*.js` next to a git command no longer blocks the line; new self-test cases cover the bypasses this could open. It also blocks `git grep -O` / `--open-files-in-pager`. The judge now reads the agent's final message (its hand-over) as well as the diff. It is also told which files were left out of the diff on purpose (`ignore_paths`) and which an allowed script rewrote (`generated_paths`), so it doesn't grade either.
- `docs/USAGE.md` and `docs/USAGE.uk.md`: the one-line prompt that sets evals up in a project that has none.
- `bin/eval-run` is locked down: the agent's default commands only read, and a suite opts in to exact ones with `allowed_tools`; the agent, checks and judge get a minimal environment (`env_pass` adds names); the judge runs without tools or settings in an empty folder. Results now list denied tool calls and any harness file the agent changed. It also works when started from a git hook, and denies git's `--output` option, which writes files, through a rule and the `bin/eval-guard` hook, which checks the parsed command so quoting can't get past.
- `bin/eval-run`, `docs/EVALS.md` and `docs/BASE_EVALS_PROMPT.md`: a project-agnostic eval runner. It reads a project's `.claude/evals/cases.yaml`, makes a git worktree at each case's base commit, runs `claude -p` on the prompt, runs the case's checks, optionally asks a judge, repeats the run and prints a pass-rate table plus results JSON, so a change to rules, skills, agents or hooks can be measured instead of guessed. Cases can carry `tags`, and `--tags` / `--changed-since REV` (with the suite's `tag_paths`) run only the cases a change can affect. The base-evals prompt sets evals up in any project. `/task` now says: if the project has specs or contracts for the work, read the matching one first.
- `install.sh` installs the curated plugins right away with `claude plugin install --scope user` (adding a missing marketplace first, skipping plugins set to `false` and ones already installed) instead of relying on the next session start, which left `document-skills` uninstalled.

## Planned
- Cross-project `orbita-connect` skill (how a product reports `/health`, metrics and deploys to the owner's dashboard), once that SDK exists.

## 0.8.0 — 2026-12-03
- Curated plugins: `install.sh` enables `frontend-design`, `typescript-lsp`, `security-guidance` (claude-plugins-official) and `document-skills` (anthropics/skills) in `~/.claude/settings.json`, adding only missing keys, and installs `typescript-language-server` + `typescript` on the laptop if missing (not in `--cloud`). `docs/PLUGINS.md` explains what is enabled, what was skipped and why, cloud sessions and how to vet a new plugin. `CLAUDE.md`: project rules beat plugin skills. ROADMAP: Playwright for cloud e2e.
- New `/release [patch|minor|major]` skill (toolkit repo only): moves the Unreleased bullets under the next version, bumps `VERSION`, commits `release: v<version>` and tags it locally; pushes and creates the GitHub release only on yes. README documents the versioning rules. The usage guide (English and Ukrainian) now opens with how the setup works, first steps and a "where to use what" table; README gets a short "How it works". `docs/ROADMAP.md` lists the planned work: git guard hooks and permissions, `/pickup` + `/ship`, `wt` with `.worktreeinclude`, MCP-skill isolation, a cloud Context7 check and per-project follow-ups.
- `neckbeard`, `rules-review`, `slack-scout`: their read-only rule now names one exception, their own `.claude/agent-memory/<agent>/` folder, so `memory: project` actually gets written.
- Context7 in cloud sessions: `install.sh --cloud` now adds it on the VM (only if missing and the `claude` CLI is there; still no shell rc). `/project-init` offers to add a token-free Context7 server to the repo's `.mcp.json`, so a cloud session loads it from the clone. README no longer claims plugins can't load in the cloud: plugins on the claude.ai account do, locally enabled ones don't; the setup script stays the way to install.
- Slash commands are now skills: `/task`, `/pickup`, `/sentry-sweep`, `/slack-scan`, `/project-init` moved from `commands/*.md` to `skills/<name>/SKILL.md` (same names, same steps, `disable-model-invocation: true` so Claude never starts them by itself; `/pickup`'s description now parses). `commands/` is gone; `install.sh` skips it when absent and moves old `~/.claude/commands/<name>.md` links that point at a removed toolkit command now living as a skill into the backup folder.
- Agents: `neckbeard`, `rules-review`, `sentry-fix`, `slack-scout` get `memory: project` (notes in the repo's `.claude/agent-memory/<agent>/`); `sidequest` gets `maxTurns: 30`.
- Clean up finished work so worktrees and branches don't eat the disk: `wt-clean` now covers every worktree (not only `../<repo>-wt/`), local branches without a worktree, squash-merged branches (PR merged per `gh`, remote gone) and the merged branch on origin; works on macOS bash 3.2. Claude runs `wt-clean --yes` at the start of `/pickup` and after a PR is merged; unmerged or dirty work is never deleted without asking.
- `logo.svg` at the root: the toolkit's logo, shown in the owner's dashboard.

## 0.7.0 — 2026-11-16
- Opus leads: the main session runs on Opus (`install.sh` sets `"model": "opus"`, today Opus 5.5). Opus owns design, plan and final review, decides per part whether to do it itself or delegate (Sonnet bounded work, Haiku bulk lookups, Opus subagent for judgment, Fable only with the owner's yes), writes complete briefs and checks every delegated result before using it; the hand-over names what went to which model.

## 0.6.0 — 2026-11-13
- Gaps noticed outside the task (errors & logs, Sentry, security, tests, performance, UX, ops) go into the project's improvements backlog (`Improvements: <path>` in the project's `CLAUDE.md`, default `docs/improvements.md`) instead of being fixed in passing or forgotten; the hand-over lists what was added.

## 0.5.0 — 2026-11-12
- Git policy per project (`Git policy: hand-over | ask | autonomous` in the project's `CLAUDE.md`, default `ask`); `/pickup`, `/sentry-sweep`, `/slack-scan` follow it. Always: no direct commits to main / master / dev / develop, no force-push, branch named after the work.
- No AI mention in commits, PRs, branch names, code comments, changelogs or Linear comments; `commit-msg` hook also strips 🤖 lines.
- `/pickup`: run the local gate even with CI; report the branch's CI run if pushed and `gh` is available.
- Linear binding per project (`Linear: workspace … · teams … · server …`); `MCP.md` explains a second workspace.
- `skills/` folder, linked into `~/.claude/skills/` by `install.sh`.
- `VERSION` file, written to `~/.claude/toolkit-version` on install.
- New `/project-init` command.
- `browser-verify`: optional mobile pass at 390×844 (overflow, tap targets, safe area).

## 0.4.1 — 2026-10-28
- Cloud branches are named after the work (`<ticket-id>-<slug>`, `fix-sentry-<slug>`, `fix-slack-<slug>`), never `claude/…`; if that push is refused, push the session's own branch and say so.
- `install.sh`: attribution also sets `sessionUrl: false`.

## 0.4.0 — 2026-10-27
- Cloud sessions: `/pickup`, `/sentry-sweep`, `/slack-scan` and the git rule in `CLAUDE.md` commit and push to Claude's own branch when `CLAUDE_CODE_REMOTE=true` (the VM is thrown away); locally nothing changes.

## 0.3.0 — 2026-10-27
- Generic agents, adapted from cdp2-frontend: `neckbeard`, `sidequest`, `rules-review`, `browser-verify`, `sentry-fix`, `slack-scout`. They read the project's CLAUDE.md for its rules; a project agent with the same name overrides them.
- `/sentry-sweep` and `/slack-scan` commands for any project.
- `install.sh` links `agents/` into `~/.claude/agents/`.

## 0.2.0 — 2026-10-27
- `toolkit-sync`: Claude commits and pushes toolkit-only changes itself.
- `CLAUDE.md`: rule for where a setup change goes (project `.claude/` vs toolkit).
- Usage guide in English and Ukrainian (`docs/USAGE.md`, `docs/USAGE.uk.md`), linked from README.

## 0.1.0 — 2026-10-27
- Global routing rules (`CLAUDE.md`), `/task`, `/pickup`.
- `wt` / `wt-clean` worktree helpers, `crc` / `crcb` Remote Control aliases.
- commit-msg hook that strips Claude attribution + `claude-hook-enable`.
- `install.sh` (local + `--cloud`), attribution off, Context7 MCP.
- Docs: README, MCP.md, MOBILE.md.
