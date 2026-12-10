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

# Remove hook script symlinks installed by setup_ai_agents.sh.
for hooks_dst in "$HOME/.claude/hooks" "$HOME/.codex/hooks" "$HOME/.cursor/hooks"; do
  if [ -L "$hooks_dst/inject-rules.sh" ]; then
    rm -f "$hooks_dst/inject-rules.sh"
  fi
done

# Remove generated hook configs, but only when they carry just the
# engineering-rules hook (a single "command" entry); never clobber a
# user-customized hooks.json.
for hooks_file in "$HOME/.cursor/hooks.json" "$HOME/.codex/hooks.json"; do
  if [ -f "$hooks_file" ] && grep -q "inject-rules" "$hooks_file" 2>/dev/null \
    && [ "$(grep -c '"command"' "$hooks_file")" = "1" ]; then
    rm -f "$hooks_file"
  fi
done
