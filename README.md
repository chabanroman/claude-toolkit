# claude-toolkit

A Claude Code setup for product teams: shared rules, slash-command workflows, review agents and an eval runner that measures whether a change to your rules or agents actually made results better. Install it once and every repo, laptop and cloud session behaves the same way.

I built it for my own daily work on Vue 3 + TypeScript products with Linear, Slack and Sentry, and can set up the same kind of harness for your team.

**Highlights**

- **Ticket to PR in one command.** `/pickup ABC-123` reads the Linear ticket and linked Sentry or Figma items, creates a branch, implements, runs your local checks and drafts the PR text and the Linear update. Nothing is posted to Linear without your yes, and commits and pushes follow the project's Git policy.
- **Evals for the harness.** `eval-run` replays real past tasks from your git history in throwaway worktrees and reports pass rate, time, tokens and cost; `eval-compare` flags regressions between two runs. Rule changes get measured, not guessed.
- **Safe by default.** Read-only review agents, a parsed-command guard for eval runs, per-project Git policy (`hand-over`, `ask` or `autonomous`), no direct commits to `main` or `dev`.
- **Same setup everywhere.** Symlinks on the laptop (`git pull` is the update), a setup script for cloud and phone sessions, no secrets in the repo.

Project-specific agents and skills stay in each project's `.claude/` (e.g. `my-app/.claude/`) and override the toolkit's ones with the same name.

**How to use it:** [English](docs/USAGE.md) · [Українською](docs/USAGE.uk.md) · **Plugins:** [PLUGINS](docs/PLUGINS.md) · **Evals:** [EVALS](docs/EVALS.md) · **What's next:** [ROADMAP](docs/ROADMAP.md)
New here? Start with **First steps** in the guide: install, connect the services, `/project-init` in each repo, then `/pickup` your first ticket.

## How it works

- **Rules first.** `CLAUDE.md` (installed as `~/.claude/CLAUDE.md`) is the global rulebook: routing, Git policies, no AI mention, Linear binding, hand-over. A project's own `CLAUDE.md` sets its policy and wins where they disagree.
- **Opus leads.** The main session runs on Opus, owns the design, plan and final check, hands bounded work to the agents and checks what comes back. Agents and `settings.json` name models by alias (`opus`, `sonnet`, `haiku`), never by pinned ID, so a new model release needs no edit here.
- **Workflows are slash commands.** `/task`, `/pickup`, `/sentry-sweep`, `/slack-scan`, `/project-init`, `/release`: skills that run only when you type them. A project agent or skill with the same name overrides the toolkit's.
- **Safety nets.** Attribution off in `settings.json` and an optional `commit-msg` hook that strips AI trailers (turn it on per repo with `claude-hook-enable`, or leave it off where a team wants AI use visible); git guard hooks are on the [roadmap](docs/ROADMAP.md).
- **Same setup everywhere.** Symlinks into `~/.claude/` on the laptop (`git pull` updates), the setup script (`install.sh --cloud`) in cloud sessions and on the phone, claude.ai connectors for Linear, Slack and Sentry.

## What's inside

| Path | What it does | Lands in |
|---|---|---|
| `CLAUDE.md` | Routing table (inline / agent / parallel / sub-tickets), Git policies, no-AI-mention rule, Linear binding, hand-over | `~/.claude/CLAUDE.md` |
| `skills/task/SKILL.md` | `/task <request>`: classify the request, say the decision in 2–3 lines, then do it | `~/.claude/skills/` |
| `skills/pickup/SKILL.md` | `/pickup ABC-123`: Linear → branch → implement → local gate → commit msg + PR text + Linear update (sent only on yes) | `~/.claude/skills/` |
| `agents/` | Generic agents: `neckbeard` (how does X work, cited), `sidequest` (side fix), `rules-review` (diff vs project rules), `browser-verify` (localhost check), `sentry-fix`, `slack-scout`. A project agent with the same name overrides one of these | `~/.claude/agents/` |
| `skills/sentry-sweep/SKILL.md`, `skills/slack-scan/SKILL.md` | `/sentry-sweep [24h]`, `/slack-scan [today]` | `~/.claude/skills/` |
| `skills/project-init/SKILL.md` | `/project-init`: create or complete the repo's CLAUDE.md (checks, Git policy, Linear binding, rules), enable the hook | `~/.claude/skills/` |
| `skills/release/SKILL.md` | `/release [patch\|minor\|major]`: cut a toolkit release (changelog, `VERSION`, local commit + tag); pushes only on yes. Works only in this repo | `~/.claude/skills/` |
| `skills/` | Every toolkit slash command is a skill, one folder each (`skills/<name>/SKILL.md`, `disable-model-invocation: true`, so it runs only when you type it). A project skill with the same name overrides one of these | `~/.claude/skills/` |
| `VERSION` | Installed version, written to `~/.claude/toolkit-version` by `install.sh`. Bumped with `CHANGELOG.md` on every release | `~/.claude/toolkit-version` |
| `bin/wt` | `wt ABC-123 [slug]`: worktree + deps + Claude with Remote Control, running `/pickup` | `PATH` |
| `bin/wt-clean` | Remove merged, clean worktrees (`--yes` to really do it) | `PATH` |
| `bin/eval-run` | `eval-run --cases .claude/evals/cases.yaml`: run a project's real past tasks through Claude in throwaway worktrees and print pass rates (measure a harness change); `--tags` / `--changed-since` run only the related cases. See [EVALS](docs/EVALS.md) | `PATH` |
| `bin/eval-compare` | `eval-compare [OLD.json NEW.json]`: compare two eval-run results case by case (pass rate, time, tokens, cost); exits 1 on a regression. See [EVALS](docs/EVALS.md) | `PATH` |
| `bin/eval-guard` | Hook that `eval-run` gives its agent: blocks git commands that write files, checked as the shell parses them | used by `eval-run` |
| `bin/toolkit-sync` | `toolkit-sync "msg"`: commit + push toolkit changes (the one repo Claude may commit to) | `PATH` |
| `bin/claude-hook-enable` | Enable the commit-msg hook in the current repo | `PATH` |
| `hooks/commit-msg` | Safety net: strips `Co-Authored-By: Claude`, `Claude-Session:`, "Generated with Claude Code", 🤖 lines | per repo |
| `shell/aliases.sh` | `crc` = `claude --remote-control`, `crcb` = the same, named after the folder and branch | `~/.zshrc` |
| `install.sh` | Symlinks all of the above, sets `attribution` off, enables the curated plugins ([PLUGINS](docs/PLUGINS.md)), adds Context7 MCP, installs `typescript-language-server` on the laptop | – |

Why a setup script and not a plugin: a cloud session (claude.ai/code, the phone) doesn't see your laptop's `~/.claude/`. That includes plugins enabled only in local `~/.claude/settings.json` and user-scope MCP servers. It runs the environment's setup script, which clones this public repo and runs `install.sh --cloud` on the VM (no secrets in the repo), and it loads plugins added to the claude.ai account (claude.ai/customize/plugins). The setup script is the supported path here. This toolkit isn't packaged as a plugin yet; that may come later. Symlinks also mean `git pull` is the whole update on the laptop.

## Install on a new machine (macOS / Linux)

```bash
git clone git@github.com:chabanroman/claude-toolkit.git ~/code/claude-toolkit
~/code/claude-toolkit/install.sh
source ~/.zshrc
```
Needs `jq` and `git`. Re-running is safe. Anything it replaces goes to `~/.claude/backup-<date>/` first.

**Update:** `cd ~/code/claude-toolkit && git pull` (re-run `install.sh` only when a new skill or agent is added; it also removes old `~/.claude/commands/` links left from when the slash commands lived in `commands/`).

## Versions and releases

Every change adds a bullet under `## Unreleased` in `CHANGELOG.md`. A release (`/release`) moves those bullets under the new version, bumps `VERSION` and tags `v<version>`:
- **patch**: fixes and wording;
- **minor**: new skills, agents, hooks or `bin/` helpers;
- **major**: breaking install or workflow changes (a renamed slash command, a new required step on every machine).

Planned work lives in [docs/ROADMAP.md](docs/ROADMAP.md).

## Cloud sessions (phone / claude.ai/code)

claude.ai → Code → environment settings → **Setup script**:
```bash
git clone --depth 1 https://github.com/chabanroman/claude-toolkit.git ~/code/claude-toolkit && ~/code/claude-toolkit/install.sh --cloud
```
For that the repo must be cloneable without auth (it holds no secrets, so it can be public). A private repo needs a token in the environment, which I'd rather avoid.
`--cloud` links the same files, adds Context7 on the VM, and skips the shell aliases. For a repo opened without this setup script, `/project-init` can put Context7 in the repo's committed `.mcp.json`; a single-repo cloud session loads that from the clone.
The project's `.claude/` (agents, skills, project commands, hooks) comes with the repo clone by itself.

## Per repo

- `claude-hook-enable`: strips Claude trailers from every commit in this repo (it respects husky / `core.hooksPath` and keeps an existing hook as `commit-msg.local`).
- Parallel tickets: `wt ABC-123`, `wt ABC-124` in two terminals, each its own branch and session. `WT_BASE=origin/dev wt …` branches off dev.

See `MCP.md` for servers and auth, and `MOBILE.md` for the phone.

## License

MIT, see [LICENSE](LICENSE).
