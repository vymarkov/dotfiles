#!/bin/sh

# Remove AI skill symlinks previously installed into ~/.agents/skills, and
# the shared global agent instruction symlinks installed by
# setup_ai_agents.sh.

root=$(CDPATH= cd -- "$(dirname "$(readlink -f "$0")")" && pwd)
skills_src="$root/.agents/skills"
skills_dst="$HOME/.agents/skills"

if [ -d "$skills_dst" ]; then
  for skill_dir in "$skills_src"/*/; do
    [ -d "$skill_dir" ] || continue
    name=$(basename "$skill_dir")
    case "$name" in
      .*) continue ;;
    esac
    target="$skills_dst/$name"
    if [ -L "$target" ]; then
      rm -f "$target"
    fi
  done
fi

# Remove shared global agent instruction symlinks installed by
# setup_ai_agents.sh.
if [ -L "$HOME/.claude/CLAUDE.md" ]; then
  rm -f "$HOME/.claude/CLAUDE.md"
fi

if [ -L "$HOME/.codex/AGENTS.md" ]; then
  rm -f "$HOME/.codex/AGENTS.md"
fi

if [ -L "$HOME/.config/opencode/AGENTS.md" ]; then
  rm -f "$HOME/.config/opencode/AGENTS.md"
fi
