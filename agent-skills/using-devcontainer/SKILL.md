---
name: using-devcontainer
description: Use when installing or adding a CLI/CI tool (linter, formatter, prettier, helmfile, jq, shellcheck, ...) to a project's devcontainer, when a command is missing inside the container, or when deciding between Dockerfile RUN, devcontainer features, mise, and devbox. Keywords: devcontainer, feature, mise, devbox, Dockerfile, npm-package, gh-release.
---

# Install a tool into a devcontainer

One tool, one home. Pick the branch by what the project **already uses**,
in the order below, and stop at the first branch whose predicate matches.
Never skip a branch because the task "is about the devcontainer": if the
project already provisions its environment with mise or devbox, that file
**is** the provisioning source for the container.

## The order

### 1. mise is the project's manager

Predicate: `mise.toml` or `.tool-versions` at the repo root.

- Container already has mise (feature `ghcr.io/devcontainers-extra/features/mise:1`
  in `devcontainer.json`, or `mise` on PATH in the image): edit only
  `mise.toml` — add the tool under `[tools]` (for npm-scoped tools the key
  is `npm:<package>`). Leave `devcontainer.json` unchanged; the mise
  feature installs from `mise.toml` on rebuild.
- Project is mise-managed but the container has no mise yet: add the mise
  feature first, then the tool entry in `mise.toml`. One source of truth —
  do not work around a missing mise with a feature or a `RUN` step.

```toml
[tools]
shellcheck = "latest"
```

### 2. devbox is the project's manager

Predicate: `devbox.json` at the repo root, and no mise config (mise wins
when both exist).

Add the package to `devbox.json` (`devbox add <pkg>` updates it for you).
That is the change — do not add a devcontainer feature for the same tool
next to it. If the container does not yet run the devbox environment
(shellenv/`devbox run`), say so and wire that up instead of silently
switching branches.

### 3. A dedicated feature exists

Predicate: no mise, no devbox, and the index at
<https://containers.dev/features> lists a feature for this exact tool.

Prefer `ghcr.io/devcontainers/features/<name>:1`; fall back to
`ghcr.io/devcontainers-extra/features/<name>:1` only when no official one
exists. Pin the major version (`:1`), and set the tool's version option
when the feature exposes one.

### 4. The tool is an npm package (generic npm feature)

Predicate: branches 1–3 missed, and the tool publishes a working npm
package with a CLI binary. Requires a Node feature/image.

```json
"features": {
  "ghcr.io/devcontainers-extra/features/npm-package:1": { "package": "prettier", "version": "3" }
}
```

Several tools at once: `npm-packages:1` with `packages: "prettier@3,eslint@9"`.

### 5. The tool ships GitHub release binaries (generic release feature)

Predicate: branches 1–4 missed, and upstream publishes per-platform
binaries on GitHub Releases.

```json
"features": {
  "ghcr.io/devcontainers-extra/features/gh-release:1": {
    "repo": "helmfile/helmfile",
    "binaryNames": "helmfile",
    "version": "latest"
  }
}
```

Use `assetRegex` only when the default platform/arch filtering picks the
wrong asset.

### 6. Fallback: Dockerfile `RUN`

Only when no branch above matches: a pinned `RUN` step in the project's
`.devcontainer/Dockerfile` using the upstream install method, version
pinned (and checksum verified where upstream publishes one). If the
project is image-based (no Dockerfile), stop and ask before creating one.

## Hard rules

- **Never install tools in `onCreateCommand`/`postCreateCommand`.** Those
  run on every container create, need `sudo`, and drift unpinned. They are
  for project setup (`npm ci`, `uv sync`), not tool provisioning.
- **Never `apt-get install` a tool that branches 1–5 can provide.** apt is
  branch 6 territory inside a Dockerfile, not a lifecycle command.
- **Pin versions** in branches 3–6 (`:1`, explicit `version`, pinned
  `RUN`). `latest` is acceptable only in `mise.toml`/`devbox.json`, where
  the lockfile/config records the resolution.
- **One home per tool.** If a branch-1/2 manager later appears, move the
  tool there and delete the feature/`RUN` entry.
- **Verify on rebuild**, in the container: `<tool> --version` prints, and
  the manager agrees (`mise ls <tool>`, inside `devbox run -- <tool>
  --version`). A config edit without a rebuild proves nothing.

## Red flags — stop

| Thought | Reality |
|---|---|
| "This is a devcontainer task, so don't touch `devbox.json`/`mise.toml`" | The manager file provisions the container. Skipping it forks the toolset. |
| "`curl … | tar` in `onCreateCommand` is quickest" | Runs every create, unpinned, needs sudo. Branches 3–5 exist for this. |
| "No mise/devbox, so `npm install -g` in `postCreateCommand`" | Use the `npm-package` feature (branch 4); lifecycle commands are for project setup. |
| "An official feature exists, add it on top of devbox" | Branch order: devbox (2) before dedicated feature (3). One home per tool. |
| "I'll add the feature and `RUN` both, to be safe" | Two homes, two versions to drift. Stop at the first matching branch. |
