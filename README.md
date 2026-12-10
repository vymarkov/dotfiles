# Dotfiles

```bash
./install.sh
```

Requires [GNU stow](https://www.gnu.org/software/stow/). Submodules are initialized by `install.sh`.

`install.sh` installs [mise](https://mise.jdx.dev/) and then runs `mise install` for the agent CLIs declared in `mise/config.toml` (Claude Code, Codex, OpenCode, Cursor Agent).

If [Nix](https://nixos.org/) is on `PATH`, `install.sh` also runs `./setup_nvim.sh` (build pinned nvim flake, shim `~/.local/bin/nvim`, headless Lazy + Treesitter). Without Nix, run `./setup_nvim.sh` yourself after installing it.

GitHub Copilot CLI: `COPILOT_HOME` points at stowed `~/.config/copilot` (settings only); this repo does not install the `copilot` binary.

Global agent instructions live in `engineering-rules.md` at the repo root: `setup_ai_agents.sh` symlinks it to `~/.claude/CLAUDE.md` (Claude Code), `~/.codex/AGENTS.md` (Codex) and `~/.config/opencode/AGENTS.md` (OpenCode). Cursor does not load global rules from files — paste the same text into Settings → Rules → User Rules manually.
