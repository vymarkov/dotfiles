---
name: devpod-lease
description: Use when starting work on an issue or PR in vymarkov/k8s-homelab that needs code changes, when asked which DevPod workspace is free or which thread uses one, and when settling or finishing a thread that holds a homelab-sandbox-* DevPod workspace.
---

# DevPod workspace leases for homelab tickets

Parallel T3 threads share a fixed pool of DevPod workspaces named
`homelab-sandbox-*`. A lease file (`~/.devpod/leases.json`) records which thread
holds which workspace. Every thread that works on a k8s-homelab ticket holds
exactly one lease while it works and gives it back when its work is done.

The pool is only `homelab-sandbox-*`. `k8s-homelab`, `homelab-infra` and any
other workspace belong to the owner: never pick one yourself, and never stop,
recreate or delete one. If the user's message tells you to work in one of
them, do that without a lease and say it is outside the pool. Workspaces
DevPod cannot load (broken config) are not in the pool; leave them alone.

All lease changes go through the script, never by editing the JSON:

```bash
lease="bash $HOME/.claude/skills/devpod-lease/scripts/devpod-lease.sh"
$lease status                                    # every pool workspace: free / leased / orphaned
$lease claim <ws> --ticket <repo#N> --link '<this thread link>'
$lease release <ws>                              # your own lease
$lease release <ws> --force                      # someone else's, only after the sweep check below
```

The thread id comes from `$T3CODE_THREAD_ID`. Exit code 3 means another thread
holds the workspace; 2 means it is not a pool workspace.

## Starting work on a ticket

Do these before any `devpod up`, `devpod ssh`, branch or code change.

1. **Sweep finished leases.** Run `$lease status`. For every leased row held by
   another thread, call `t3_thread_read` with that `threadId` and `limit: 1`.
   If `settled` is true and `openPullRequestCount` is 0, run
   `$lease release <ws> --force`. Otherwise leave it, and if its `updatedAt` is
   more than 3 days old, mark that row "stale" in your report. Never release a
   stale lease on age alone.
2. **Report who holds what.** Show the user the pool as a table: workspace,
   holder thread `link` (verbatim from `t3_thread_read`), ticket, since. Free
   rows say "free".
3. **Claim one free workspace** with your ticket and your own thread `link`
   (from `t3_thread_read` on `$T3CODE_THREAD_ID`). If `claim` exits 3, another
   thread won the race: run `status` again and pick another free one.
4. **No free workspace:** stop and ask the user. Show the table, include the
   stale marks, and offer: wait, create a new `homelab-sandbox-<next N>`, or
   take over a named lease. Do not create, reuse or take over a workspace
   until the user picks one.
5. Say in your first message which workspace you claimed.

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
| "103 looks idle, nobody is using it" | Idle is not free. Only the lease file says who holds it. |
| "Settle means clean up, so I'll delete the workspace" | Release the lease. The workspace stays for the next thread. |
| "That lease is a week old, it must be abandoned" | Stale is shown, not released. Only settled + no open PRs frees it. |
| "k8s-homelab is free, I'll use that" | Not in the pool. It belongs to the owner. |
