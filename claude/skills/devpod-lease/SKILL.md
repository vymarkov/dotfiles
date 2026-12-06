---
name: devpod-lease
description: Use when starting work on a GitHub issue or PR that needs code changes in any repo, when asked which DevPod workspace is free or which thread uses one, and when settling or finishing a thread that holds a DevPod *-sandbox-* workspace.
---

# DevPod workspace leases

Parallel T3 threads share DevPod sandbox workspaces. A lease file
(`~/.devpod/leases.json`) records which thread holds which workspace. Every
thread that works on a ticket in a repo with a sandbox pool holds exactly one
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

All lease changes go through the script, never by editing the JSON:

```bash
lease="bash $HOME/.claude/skills/devpod-lease/scripts/devpod-lease.sh"
$lease status --repo <owner/name>                # the repo's pool: free / leased / orphaned
$lease status                                    # every pool, all repos
$lease claim <ws> --ticket <owner/name#N> --link '<this thread link>'
$lease release <ws>                              # your own lease
$lease release <ws> --force                      # someone else's, only after the sweep check below
```

The thread id comes from `$T3CODE_THREAD_ID`. Exit code 3 means another thread
holds the workspace; 2 means it is not in any pool.

## Starting work on a ticket

Do these before any `devpod up`, `devpod ssh`, branch or code change.

1. **Find the pool.** Run `$lease status --repo <owner/name>` for the ticket's
   repo. If it lists no workspaces, the repo has no pool: this skill does not
   apply, work as usual.
2. **Sweep finished leases.** For every leased row held by another thread,
   call `t3_thread_read` with that `threadId` and `limit: 1`. If `settled` is
   true and `openPullRequestCount` is 0, run `$lease release <ws> --force`.
   Otherwise leave it, and if its `updatedAt` is more than 3 days old, mark
   that row "stale" in your report. Never release a stale lease on age alone.
3. **Report who holds what.** Show the user the repo's pool as a table:
   workspace, holder thread `link` (verbatim from `t3_thread_read`), ticket,
   since. Free rows say "free".
4. **Claim one free workspace** with your ticket and your own thread `link`
   (from `t3_thread_read` on `$T3CODE_THREAD_ID`). If `claim` exits 3, another
   thread won the race: run `status` again and pick another free one.
5. **No free workspace:** stop and ask the user. Show the table, include the
   stale marks, and offer: wait, create a new sandbox (same prefix as the
   pool, next free number), or take over a named lease. Do not create, reuse
   or take over a workspace until the user picks one.
6. Say in your first message which workspace you claimed.

## Finishing: settle and release

Settling is `t3_thread_organize` with `action: "settle"`; it applies at turn
end. When the user asks to settle, settle. The lease decision is separate:
release only when every PR of this thread is merged or closed
(`list_thread_pull_requests`; a thread with no PRs counts as done).

- All PRs merged or closed: run `$lease release <ws>`, then settle.
- A PR is still open: settle, keep the lease, and tell the user which PR
  holds it. The next thread's sweep frees it once that PR is merged or closed.

Releasing means removing the lease entry. The workspace stays as it is for the
next thread: do not `devpod delete`, `devpod stop`, reset it or clean it up.

## Red flags — stop

| Thought | Reality |
|---|---|
| "The user is in a hurry, I'll just make my own workspace" | New workspaces are the user's call when the pool is full. Ask. |
| "This sandbox looks idle, nobody is using it" | Idle is not free. Only the lease file says who holds it. |
| "Settle means clean up, so I'll delete the workspace" | Release the lease. The workspace stays for the next thread. |
| "That lease is a week old, it must be abandoned" | Stale is shown, not released. Only settled + no open PRs frees it. |
| "That non-sandbox workspace is free, I'll use that" | Not in the pool. It belongs to the owner. |
| "This repo's sandboxes are busy, another repo's sandbox is free" | A pool serves only its own repo; `claim` refuses it (exit 2). |
