# Plugins

Plugins add skills, agents, hooks, MCP servers and language servers. Every one costs context or adds behaviour in every session, so the toolkit enables a short, curated list and says why for each.

## Enabled by `install.sh`

`install.sh` merges these into `~/.claude/settings.json` (`enabledPlugins`, plus `extraKnownMarketplaces` for `anthropics/skills`). It only adds missing keys, so a plugin you set to `false` stays off. With the `claude` CLI available it then installs them right away (`claude plugin install … --scope user`, adding a missing marketplace first), because a marketplace that a session adds from settings doesn't always download its plugins on that start. Without the CLI, Claude Code downloads them at a later start. Check with `/plugin` → Installed, or `claude plugin list`.

| Plugin | Marketplace | Why |
|---|---|---|
| `frontend-design` | `claude-plugins-official` | Better UI work when a project has no design system of its own. **A project's design rules win** (e.g. orbita: only tokens from `packages/ui`); see `CLAUDE.md`, "Project rules beat plugin skills". |
| `typescript-lsp` | `claude-plugins-official` | Type errors and go-to-definition straight from the language server instead of grepping. Needs `typescript-language-server` and `typescript`, which `install.sh` installs globally with npm if missing (laptop only). |
| `security-guidance` | `claude-plugins-official` | Warns while editing when code looks like a common security mistake (injection, unsafe eval, secrets). Cheap, and it backs up the "security gap" part of the improvements backlog. |
| `document-skills` | `anthropic-agent-skills` (`anthropics/skills`) | Read and write .docx, .xlsx, .pptx and .pdf when a ticket ships one or asks for one. |

`claude-plugins-official` is added by Claude Code itself on the first interactive session. `anthropic-agent-skills` is declared by `install.sh`.

## Deliberately skipped

| Plugin | Why not |
|---|---|
| `commit-commands` | Commits, pushes and opens PRs its own way. That conflicts with the Git policies (`hand-over` / `ask` / `autonomous`) and with `/pickup`'s steps. |
| Superpowers, `feature-dev` | Complete workflows of their own (plan → build → review). They compete with `CLAUDE.md` routing, `/task` and `/pickup`, and Claude would follow two processes at once. |
| GitHub, Context7, Figma, Linear MCP plugins | Already covered: `gh` CLI for GitHub, Context7 from `install.sh`, Figma and Linear through claude.ai connectors or a project's `.mcp.json`. A second copy of the same server only costs context. |

## Cloud sessions

Plugins enabled in your laptop's `~/.claude/settings.json` don't come along to a cloud session. In cloud sessions:
- add plugins to your claude.ai account at **claude.ai/customize/plugins**, then start a new session;
- `typescript-lsp` does nothing there: cloud sessions don't start plugin language servers, so `install.sh --cloud` skips the binaries.

`install.sh --cloud` still writes the same settings on the VM. Whether a cloud session then downloads them isn't documented; the claude.ai account is the supported route.

## Adding a plugin

- **Review it first.** `/plugin` → the plugin → details: see which skills, agents, **hooks** and **MCP servers** it brings. Hooks run commands on your machine, and MCP servers can reach the network. Install only from marketplaces you trust (Anthropic's, or a repo you have read).
- **Check for overlap.** Does it duplicate an agent, a skill, a command, a connector or a Git rule we already have? If it does, add it to "Deliberately skipped" instead.
- **For every machine:** add it to the list in `install.sh` and to the table above, then add a line to `CHANGELOG.md`. **For one project only:** that project's `.claude/settings.json` (collaborators still install it themselves).
