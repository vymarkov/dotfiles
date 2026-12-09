---
name: devpod-lease
description: Use when starting work on a GitHub issue or PR that needs code changes in any repo, when asked which DevPod workspace is free or who uses one, when opening a PR from a DevPod sandbox, and when finishing, closing out or settling work that holds a DevPod *-sandbox-* workspace.
---

# DevPod workspace leases

Parallel agent sessions (T3 Code threads, Claude Code, Cursor, OpenCode,
Codex, ...) share DevPod sandbox workspaces. A lease file
(`~/.devpod/leases.json`) records which session holds which workspace. Every
session that works on a ticket in a repo with a sandbox pool holds exactly one
lease while it works and gives it back when its work is done.

A repo's **pool** is every DevPod workspace whose id contains `-sandbox-` and
whose git source is that repo (for example `homelab-sandbox-103` for
`vymarkov/k8s-homelab`, `dotfiles-sandbox-1` for `vymarkov/dotfiles`). The
script finds the pool from `devpod list`; there is nothing to configure.

Every other workspace (`k8s-homelab`, `homelab-infra`, local-folder ones)
belongs to the owner: never pick one yourself, and never stop, recreate or
delete one. If the user's message tells you to work in one of them, do that
without a lease and say it is outside the pool. Workspaces DevPod cannot load
(broken config) are not in any pool; leave them alone.

## The script

All lease changes go through the script, never by editing the JSON. Run it on
the host, never inside a sandbox (`devpod ssh`): the lease file lives on the
host. It needs `bash`, `jq`, `flock`, `devpod`, and `gh` for `check`.

```bash
lease="bash $HOME/.agents/skills/devpod-lease/scripts/devpod-lease.sh"
$lease status --repo <owner/name>          # the repo's pool: free / leased / orphaned
$lease claim <ws> --ticket <owner/name#N> --link '<where this session lives>'
$lease pr <ws> <pr-url>                    # record a PR you opened from this lease
$lease check --repo <owner/name>           # leases with PR verdict: done / open / no-prs / unknown
$lease release <ws>                        # your own lease
$lease release <ws> --force                # someone else's, only after the finished-lease check
```

Exit code 3 means another session holds the workspace; 2 means it is not in
the ticket repo's pool.

## Your holder id

- **Inside T3 Code** (`$T3CODE_THREAD_ID` is set): the script uses the thread
  id by itself. Your `--link` is your thread `link` from `t3_thread_read`.
- **Anywhere else:** your holder id is `<agent>:<owner/name>#<N>`, for example
  `cursor:vymarkov/k8s-homelab#150` or `opencode:vymarkov/dotfiles#31`. Pass
  `--holder <id>` on every `claim`, `pr` and release of your own lease
  (`release --force` needs none). Your `--link` is the branch name you work on.

## Finished-lease check

Run `$lease check --repo <owner/name>`. A lease held by someone else is
**finished** when:

- KIND `t3`: `t3_thread_read` on that holder (`limit: 1`) shows `settled` true
  and `openPullRequestCount` 0. Without T3 tools, use the `agent` rule.
- KIND `agent`: VERDICT is `done` (it has PRs and all are merged or closed).

Only a finished lease may be released with `--force`. A lease that is not
finished and is older than 3 days (SINCE, or `updatedAt` for T3 threads) is
**stale**: show it, never release it on age alone.

## Starting work on a ticket

Do these before any `devpod up`, `devpod ssh`, branch or code change.

1. **Find the pool.** Run `$lease status --repo <owner/name>` for the
   ticket's repo. If it lists no workspaces, the repo has no pool: this skill
   does not apply, work as usual.
2. **Sweep.** Run the finished-lease check and `release --force` every
   finished lease.
3. **Report who holds what.** Show the user the repo's pool as a table:
   workspace, holder (T3 thread `link` verbatim, otherwise the holder id),
   ticket, since, stale mark. Free rows say "free".
4. **Claim one free workspace.** If `claim` exits 3, another session won the
   race: run `status` again and pick another free one.
5. **No free workspace:** stop and ask the user. Show the table and offer:
   wait, create a new sandbox (same prefix as the pool, next free number), or
   take over a named lease. Do not create, reuse or take over a workspace
   until the user picks one.
6. Say in your first message which workspace you claimed.
7. The workspace may still hold the previous session's branch. Start your
   work on a new branch from the repo's default branch.

While working, run `$lease pr <ws> <url>` right after you open each PR.

## Running commands on the host (SSH, not `devpod ssh --`)

Run **lease** commands on the host. Run **git**, **devbox**, **kubectl**, and
**just** on the sandbox through SSH from the host — not through
`devpod ssh <ws> -- …` (positional args are unreliable) and not through plain
`docker exec` (no DevPod git/docker credential helper).

### How DevPod exposes SSH

On `devpod up`, DevPod appends a block to the SSH config file (`--configure-ssh`,
default **true**). Context option `SSH_CONFIG_PATH` overrides the file; otherwise
it is `~/.ssh/config`. Each workspace gets a host alias:

`<workspace-id>.devpod` (example: `homelab-sandbox-102.devpod`)

The block is delimited by comments `# DevPod Start <host>` … `# DevPod End <host>`
and sets `User node`, `ProxyCommand … devpod ssh --stdio … <workspace-id>`, etc.
OpenSSH connects through that alias; the ProxyCommand starts the DevPod tunnel,
credentials server (git helper on `localhost:12049`), and docker credential
helper inside the container.

### Check SSH is ready before connecting

Run on the **host** after `devpod up` (or when SSH fails):

```bash
ws=<workspace-id>          # e.g. homelab-sandbox-102
host="${ws}.devpod"
cfg="${SSH_CONFIG_PATH:-$HOME/.ssh/config}"

devpod status "$ws" | grep -q "Running" || {
  echo "Workspace not running; run: devpod up $ws --ide none" >&2
  exit 1
}

grep -q "# DevPod Start ${host}" "$cfg" || {
  echo "No DevPod SSH block for $host in $cfg; run: devpod up $ws --ide none --configure-ssh" >&2
  exit 1
}

ssh -G "$host" 2>/dev/null | grep -q '^proxycommand ' || {
  echo "OpenSSH cannot resolve ProxyCommand for $host" >&2
  exit 1
}
```

If the block is missing or stale (DevPod binary path in `ProxyCommand` changed
after a Nix upgrade), run `devpod up "$ws" --ide none` again to refresh the
config.

### Run a remote command (preferred)

Use the **`.devpod` host alias** and a single remote shell — GitHub git and
`gh` inside the sandbox depend on this path:

```bash
ws=homelab-sandbox-102
host="${ws}.devpod"
repo=/workspaces/"$ws"    # git-based DevPod workspaces

ssh "$host" "bash -c 'cd ${repo} && devbox run -- bash -c \"git fetch origin\"'"
```

- Use `devbox run -- bash -c '…'`, not `bash -lc`, inside the sandbox (see
  `docs/agents/sandbox-testing.md` in k8s-homelab).
- For git: **do not** use `docker exec` unless you intentionally inject
  credentials another way; helper calls to `http://localhost:12049/git-credentials`
  only work when the tunnel is up via `ssh "$host"`.
- Avoid `devpod ssh "$ws" -- command` (starts bare `zsh`, often fails with
  `Error tunneling to container`). `devpod ssh --command '…'` can run the
  command but often exits non-zero even on success; prefer `ssh "$host" '…'`.

## Finishing

Release only when every PR of this work is merged or closed. Your own
`check` row shows it: VERDICT `done`, or `no-prs` if you opened none. In T3,
`list_thread_pull_requests` also works.

- **Inside T3 Code**, when the user asks to settle: settle with
  `t3_thread_organize` (`action: "settle"`, applies at turn end). If all PRs
  are merged or closed, `release` first. If a PR is still open, settle anyway,
  keep the lease and tell the user which PR holds it; the next session's
  sweep frees it once that PR closes.
- **Anywhere else**, when the user says the work is finished or done: if all
  PRs are merged or closed, `release`. If a PR is still open, keep the lease
  and tell the user which PR holds it; the next session's sweep frees it once
  that PR closes, because you recorded it with `$lease pr`.

Releasing means removing the lease entry. The workspace stays as it is for the
next session: do not `devpod delete`, `devpod stop`, reset it or clean it up.

## Red flags — stop

| Thought | Reality |
|---|---|
| "The user is in a hurry, I'll just make my own workspace" | New workspaces are the user's call when the pool is full. Ask. |
| "This sandbox looks idle, nobody is using it" | Idle is not free. Only the lease file says who holds it. |
| "Done means clean up, so I'll delete the workspace" | Release the lease. The workspace stays for the next session. |
| "That lease is a week old, it must be abandoned" | Stale is shown, not released. Only a finished lease is freed. |
| "That non-sandbox workspace is free, I'll use that" | Not in the pool. It belongs to the owner. |
| "This repo's sandboxes are busy, another repo's sandbox is free" | A pool serves only its own repo; `claim` refuses it (exit 2). |
| "I opened a PR, recording it is optional" | Unrecorded PRs make your lease look `no-prs` to other agents; it is never freed for them. |
| "`devpod ssh ws -- git fetch` is the documented way" | Use `ssh ws.devpod` after the SSH block check; positional `devpod ssh` breaks the tunnel and git credentials. |
| "`docker exec` is faster for git" | No credential helper; use `ssh ws.devpod` for GitHub from the sandbox checkout. |
| "`devpod ssh ws -- git fetch` is the documented way" | Use `ssh ws.devpod` after the SSH block check; positional `devpod ssh` breaks the tunnel and git credentials. |
| "`docker exec` is faster for git" | No credential helper; use `ssh ws.devpod` for GitHub from the sandbox checkout. |