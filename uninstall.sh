#!/bin/sh

if [ -L "$HOME/.cursor/cli-config.json" ]; then
  rm -f "$HOME/.cursor/cli-config.json"
fi

if [ -L "$HOME/.zshrc" ]; then
  rm -f "$HOME/.zshrc"
fi

if [ -L "$HOME/.claude/CLAUDE.md" ]; then
  rm -f "$HOME/.claude/CLAUDE.md"
fi

if [ -L "$HOME/.codex/AGENTS.md" ]; then
  rm -f "$HOME/.codex/AGENTS.md"
fi

if [ -L "$HOME/.config/opencode/AGENTS.md" ]; then
  rm -f "$HOME/.config/opencode/AGENTS.md"
fi

./uninstall_ai_agents.sh

stow --delete . # To remove symlinks
