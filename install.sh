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

# Point the opus / sonnet aliases at the current models until Claude Code maps them there itself.
# Agents keep `model: opus` / `model: sonnet`; only these two lines change on the next release.
model_env='{"ANTHROPIC_DEFAULT_OPUS_MODEL": "claude-opus-5-6", "ANTHROPIC_DEFAULT_SONNET_MODEL": "claude-sonnet-5-6"}'
if [ "$(jq -c --argjson m "$model_env" '(.env // {}) | with_entries(select(.key | IN($m | keys[]))) == $m' "$settings")" != "true" ]; then
  mkdir -p "$backup"
  cp "$settings" "$backup/settings.json"
  tmp="$(mktemp)"
  jq --argjson m "$model_env" '.env = ((.env // {}) + $m)' "$settings" > "$tmp" && mv "$tmp" "$settings"
  echo "pointed opus/sonnet aliases at claude-opus-5-6 / claude-sonnet-5-6 in $settings"
fi

# Curated plugins (docs/PLUGINS.md). Adds only missing keys: a plugin you turned off (false) stays off.
toolkit_plugins="frontend-design@claude-plugins-official typescript-lsp@claude-plugins-official security-guidance@claude-plugins-official document-skills@anthropic-agent-skills"
plugins_jq='
  .extraKnownMarketplaces = ({"anthropic-agent-skills": {"source": {"source": "github", "repo": "anthropics/skills"}}}
                             + (.extraKnownMarketplaces // {}))
  | .enabledPlugins = (($p | split(" ") | map({key: ., value: true}) | from_entries) + (.enabledPlugins // {}))'
if [ "$(jq -cS --arg p "$toolkit_plugins" "$plugins_jq" "$settings")" != "$(jq -cS . "$settings")" ]; then
  mkdir -p "$backup"
  cp "$settings" "$backup/settings.json"
  tmp="$(mktemp)"
  jq --arg p "$toolkit_plugins" "$plugins_jq" "$settings" > "$tmp" && mv "$tmp" "$settings"
  echo "added toolkit plugins to $settings"
fi

# Install them now instead of waiting for a session start: a marketplace that a session adds from settings
# doesn't always download its plugins on that same start. Skips plugins set to false and ones already installed.
# Needs the claude CLI; without it, Claude Code downloads them at a later start.
if command -v claude >/dev/null; then
  markets="$(claude plugin marketplace list --json 2>/dev/null | jq -r '.[].name' 2>/dev/null || true)"
  installed="$(claude plugin list --json 2>/dev/null | jq -r '.[].id' 2>/dev/null || true)"
  for p in $toolkit_plugins; do
    [ "$(jq -r --arg p "$p" '.enabledPlugins[$p]' "$settings")" = "true" ] || continue
    printf '%s\n' "$installed" | grep -qxF "$p" && continue
    m="${p#*@}"
    if ! printf '%s\n' "$markets" | grep -qxF "$m"; then
      case "$m" in
        claude-plugins-official) repo="anthropics/claude-plugins-official" ;;
        anthropic-agent-skills) repo="anthropics/skills" ;;
        *) repo="" ;;
      esac
      if [ -n "$repo" ] && claude plugin marketplace add "$repo" >/dev/null 2>&1; then
        markets="$(printf '%s\n%s' "$markets" "$m")"
      fi
    fi
    if claude plugin install "$p" --scope user >/dev/null 2>&1; then
      echo "installed plugin $p"
    else
      echo "could not install plugin $p; it should download at the next Claude Code start, or run: claude plugin install $p"
    fi
  done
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
