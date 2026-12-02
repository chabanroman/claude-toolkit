#!/usr/bin/env bash
# claude-toolkit installer. Safe to re-run; updates are `git pull` (files are symlinked, not copied).
#
#   ./install.sh            macOS / Linux: symlink into ~/.claude, merge settings and plugins, add shell aliases,
#                           add Context7 MCP, install typescript-language-server if missing
#   ./install.sh --cloud    cloud session setup script: same files and settings, Context7 MCP on the VM;
#                           no shell rc, aliases or language server
#                           (Linear, Slack, Sentry come from the claude.ai connectors)
set -euo pipefail

toolkit="$(cd "$(dirname "$0")" && pwd)"
claude_dir="$HOME/.claude"
backup="$claude_dir/backup-$(date +%Y%m%d-%H%M%S)"
cloud="${1:-}"

mkdir -p "$claude_dir/agents" "$claude_dir/skills"

# Back up a real file before replacing it with a symlink; leave our own symlinks alone.
link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mkdir -p "$backup"
    mv "$dst" "$backup/"
    echo "backed up $dst -> $backup/"
  fi
  ln -s "$src" "$dst"
  echo "linked $dst"
}

link "$toolkit/CLAUDE.md" "$claude_dir/CLAUDE.md"
# Slash commands now live as skills (skills/<name>/SKILL.md). If commands/ ever comes back, link it;
# the -e test skips the literal "*.md" bash leaves when the glob matches nothing (bash 3.2 safe).
if [ -d "$toolkit/commands" ]; then
  mkdir -p "$claude_dir/commands"
  for f in "$toolkit"/commands/*.md; do
    [ -e "$f" ] || continue
    link "$f" "$claude_dir/commands/$(basename "$f")"
  done
fi
# Remove stale ~/.claude/commands/<name>.md symlinks that point into this toolkit at a file that no
# longer exists, when the same name now lives as skills/<name>/. Backed up first, like link() does.
# Real files and symlinks pointing elsewhere are left alone.
if [ -d "$claude_dir/commands" ]; then
  for dst in "$claude_dir"/commands/*.md; do
    [ -L "$dst" ] || continue
    target="$(readlink "$dst")"
    case "$target" in
      "$toolkit"/*) ;;
      *) continue ;;
    esac
    [ -e "$target" ] && continue
    [ -d "$toolkit/skills/$(basename "$dst" .md)" ] || continue
    mkdir -p "$backup"
    mv "$dst" "$backup/"
    echo "removed stale $dst -> $target (moved to $backup/)"
  done
fi
# A project's own agent with the same name wins over these, so a project can keep a more specific version.
for f in "$toolkit"/agents/*.md; do
  link "$f" "$claude_dir/agents/$(basename "$f")"
done
# Skills are directories (skills/<name>/SKILL.md + files). Same override rule: a project skill with the same name wins.
for d in "$toolkit"/skills/*/; do
  [ -d "$d" ] || continue
  d="${d%/}"
  link "$d" "$claude_dir/skills/$(basename "$d")"
done

# Machine-readable version of what's installed.
cp "$toolkit/VERSION" "$claude_dir/toolkit-version"

# Commits and PRs carry no Claude attribution.
settings="$claude_dir/settings.json"
[ -f "$settings" ] || echo '{}' > "$settings"
if [ "$(jq -c '.attribution // null' "$settings")" != '{"commit":"","pr":"","sessionUrl":false}' ]; then
  mkdir -p "$backup"
  cp "$settings" "$backup/settings.json"
  tmp="$(mktemp)"
  jq '.attribution = {"commit": "", "pr": "", "sessionUrl": false}' "$settings" > "$tmp" && mv "$tmp" "$settings"
  echo "set attribution off in $settings"
fi

# The main session runs on Opus: it leads and decides what to delegate (CLAUDE.md, "Models: Opus leads").
if [ "$(jq -r '.model // ""' "$settings")" != "opus" ]; then
  mkdir -p "$backup"
  cp "$settings" "$backup/settings.json"
  tmp="$(mktemp)"
  jq '.model = "opus"' "$settings" > "$tmp" && mv "$tmp" "$settings"
  echo "set model to opus in $settings"
fi

# Curated plugins (docs/PLUGINS.md). Adds only missing keys: a plugin you turned off (false) stays off.
# claude-plugins-official registers itself on the first interactive session; anthropics/skills is declared here.
# Plugins set to true in user settings are downloaded at the next session start.
plugins_jq='
  .extraKnownMarketplaces = ({"anthropic-agent-skills": {"source": {"source": "github", "repo": "anthropics/skills"}}}
                             + (.extraKnownMarketplaces // {}))
  | .enabledPlugins = ({"frontend-design@claude-plugins-official": true,
                        "typescript-lsp@claude-plugins-official": true,
                        "security-guidance@claude-plugins-official": true,
                        "document-skills@anthropic-agent-skills": true}
                       + (.enabledPlugins // {}))'
if [ "$(jq -cS "$plugins_jq" "$settings")" != "$(jq -cS . "$settings")" ]; then
  mkdir -p "$backup"
  cp "$settings" "$backup/settings.json"
  tmp="$(mktemp)"
  jq "$plugins_jq" "$settings" > "$tmp" && mv "$tmp" "$settings"
  echo "added toolkit plugins to $settings (downloaded at the next Claude Code start)"
fi

# Context7: current docs for the library versions a project actually uses. No auth needed, no key written.
# Runs in --cloud too: user scope on the cloud VM is that VM's own ~/.claude.json, read when Claude Code starts
# after the setup script. A project's committed .mcp.json (/project-init) covers cloud sessions without it.
if ! command -v claude >/dev/null; then
  echo "claude CLI not found, skipped Context7 MCP"
elif ! claude mcp get context7 >/dev/null 2>&1; then
  claude mcp add --scope user --transport http context7 https://mcp.context7.com/mcp
fi

if [ "$cloud" = "--cloud" ]; then
  echo "cloud install done"
  exit 0
fi

# Shell aliases + bin/ on PATH.
line="[ -f \"$toolkit/shell/aliases.sh\" ] && source \"$toolkit/shell/aliases.sh\""
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  if [ -f "$rc" ] && ! grep -qF "$toolkit/shell/aliases.sh" "$rc"; then
    printf '\n# claude-toolkit\n%s\n' "$line" >> "$rc"
    echo "added aliases to $rc"
  fi
done

# typescript-lsp needs the language server binary. Laptop only: cloud sessions don't start plugin language servers.
if ! command -v typescript-language-server >/dev/null || ! command -v tsc >/dev/null; then
  if command -v npm >/dev/null; then
    npm install -g typescript-language-server typescript
  else
    echo "npm not found, skipped typescript-language-server (needed by typescript-lsp)"
  fi
fi

echo
echo "Done. Open a new terminal (or: source ~/.zshrc). Remaining manual steps: MCP.md"
