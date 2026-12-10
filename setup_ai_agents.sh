#!/bin/sh
set -e

# Restore third-party skills from skills-lock.json and symlink local
# agent-skills/* into ~/.agents/skills and ~/.claude/skills (Claude Code
# reads its own skills dir, not ~/.agents/skills). Cursor, OpenCode and
# Codex use ~/.agents/skills. Finally, symlink engineering-rules.md (the
# shared global agent instructions) into each agent's global config file,
# and install the sessionStart/SessionStart hooks that deliver the same
# rules to Cursor (no global-rules file support) and re-inject them in
# Codex after compaction. See docs/hook-configuration-for-engineering-rules.md.

if ! command -v node >/dev/null 2>&1; then
  echo "Node.js is required to install AI skills (node not found on PATH)" >&2
  exit 1
fi

root=$(CDPATH= cd -- "$(dirname "$(readlink -f "$0")")" && pwd)
cd "$root"

if [ ! -f skills-lock.json ]; then
  echo "skills-lock.json not found in $root" >&2
  exit 1
fi

npx --yes skills@1.8.1 experimental_install

# experimental_install only writes to "$root/.agents/skills" (project-relative
# to this script's cwd) and has no -g/--global flag, so it can't reach the real
# per-agent global dirs itself. Fan restored and repo-authored skills out manually.
for skills_src in "$root/.agents/skills" "$root/agent-skills"; do
  [ -d "$skills_src" ] || continue
  for skills_dst in "$HOME/.agents/skills" "$HOME/.claude/skills"; do
    mkdir -p "$skills_dst"
    for skill_dir in "$skills_src"/*/; do
      [ -d "$skill_dir" ] || continue
      name=$(basename "$skill_dir")
      case "$name" in
        .*) continue ;;
      esac
      ln -sfn "${skill_dir%/}" "$skills_dst/$name"
    done
  done
done

# Shared global agent instructions: one source file, symlinked into each
# agent's global config.
# A pre-existing regular file is moved to <name>.bak, never overwritten.
for rules_dst in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md" "$HOME/.config/opencode/AGENTS.md"; do
  mkdir -p "$(dirname "$rules_dst")"
  if [ -f "$rules_dst" ] && [ ! -L "$rules_dst" ]; then
    mv "$rules_dst" "$rules_dst.bak"
    echo "backed up $rules_dst to $rules_dst.bak" >&2
  fi
  ln -sfn "$root/engineering-rules.md" "$rules_dst"
done

# Hooks delivery (variant C — see
# docs/hook-configuration-for-engineering-rules.md). Cursor has no
# file-based global rules, so engineering-rules.md reaches it via a
# sessionStart hook that injects additional_context. Codex gets a
# SessionStart hook matched on "compact" only, re-injecting the rules
# after compaction without duplicating them at normal startup. Claude
# Code and OpenCode keep loading the symlinked instruction files above
# (Claude Code already reloads CLAUDE.md after compaction).
mkdir -p "$HOME/.codex/hooks" "$HOME/.cursor/hooks"
for hooks_dst in "$HOME/.codex/hooks" "$HOME/.cursor/hooks"; do
  ln -sfn "$root/agent-hooks/inject-rules.sh" "$hooks_dst/inject-rules.sh"
done

cursor_hooks="$HOME/.cursor/hooks.json"
if [ ! -e "$cursor_hooks" ]; then
  cat > "$cursor_hooks" <<'EOF'
{
  "version": 1,
  "hooks": {
    "sessionStart": [
      { "command": "./hooks/inject-rules.sh cursor" }
    ]
  }
}
EOF
elif ! grep -q "inject-rules" "$cursor_hooks" 2>/dev/null; then
  echo "warning: $cursor_hooks exists without the engineering-rules hook; merge manually:" >&2
  echo '  "sessionStart": [{ "command": "./hooks/inject-rules.sh cursor" }]' >&2
fi

codex_hooks="$HOME/.codex/hooks.json"
if [ ! -e "$codex_hooks" ]; then
  cat > "$codex_hooks" <<EOF
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "compact",
        "hooks": [
          { "type": "command", "command": "$HOME/.codex/hooks/inject-rules.sh" }
        ]
      }
    ]
  }
}
EOF
  echo "Codex: run /hooks once to trust the engineering-rules SessionStart hook." >&2
elif ! grep -q "inject-rules" "$codex_hooks" 2>/dev/null; then
  echo "warning: $codex_hooks exists without the engineering-rules hook; add a SessionStart hook (matcher \"compact\") running $HOME/.codex/hooks/inject-rules.sh" >&2
fi
