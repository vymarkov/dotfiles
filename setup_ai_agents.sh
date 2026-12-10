#!/bin/sh
set -e

# Restore third-party skills from skills-lock.json and symlink local
# agent-skills/* into ~/.agents/skills and ~/.claude/skills (Claude Code
# reads its own skills dir, not ~/.agents/skills). Cursor, OpenCode and
# Codex use ~/.agents/skills. Finally, symlink engineering-rules.md (the
# shared global agent instructions) into each agent's global config file.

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
# agent's global config. Cursor has no file-based global rules (Settings →
# Rules → User Rules are account-stored), so paste engineering-rules.md there
# manually; see README.md.
mkdir -p "$HOME/.claude" "$HOME/.codex" "$HOME/.config/opencode"
ln -sfn "$root/engineering-rules.md" "$HOME/.claude/CLAUDE.md"
ln -sfn "$root/engineering-rules.md" "$HOME/.codex/AGENTS.md"
ln -sfn "$root/engineering-rules.md" "$HOME/.config/opencode/AGENTS.md"
