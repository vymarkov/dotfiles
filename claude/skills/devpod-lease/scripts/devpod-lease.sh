#!/usr/bin/env bash
# Lease registry for DevPod sandbox workspaces shared by parallel agent threads.
#
#   devpod-lease.sh status  [--repo <owner/name>]
#   devpod-lease.sh claim   <workspace> --ticket <owner/name#N> [--link <thread link>] [--thread <id>]
#   devpod-lease.sh release <workspace> [--thread <id>] [--force]
#
# A repo's pool is every workspace DevPod can load whose id contains "-sandbox-"
# and whose git source is that repo. --repo takes owner/name or a clone URL.
# --thread defaults to $T3CODE_THREAD_ID. Leases live in one JSON file guarded by
# flock, so two threads claiming at once cannot both win.
#
# Env overrides (mainly for tests):
#   DEVPOD_LEASES_FILE   lease file (default ~/.devpod/leases.json)
#   DEVPOD_LEASE_POOL    ERE that pool workspace ids must match (default -sandbox-)
#   DEVPOD_BIN           devpod binary (default devpod)
#
# Exit codes: 0 ok, 1 usage/runtime error, 2 workspace not in any pool, 3 held by another thread.
set -euo pipefail

leases=${DEVPOD_LEASES_FILE:-$HOME/.devpod/leases.json}
pool_re=${DEVPOD_LEASE_POOL:--sandbox-}
devpod=${DEVPOD_BIN:-devpod}

die() { echo "devpod-lease: $1" >&2; exit "${2:-1}"; }

usage() { sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }

# owner/name, lowercase, from owner/name or any https/ssh clone URL.
norm_jq='ascii_downcase | sub("^(https?://|ssh://)?([^@/]+@)?[^/:]+[/:]"; "") | sub("/+$"; "") | sub("\\.git$"; "")'
norm() {
  case $1 in
    */*/*|*:*) jq -rn --arg r "$1" "\$r | $norm_jq" ;;
    *) printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]' ;;
  esac
}

# "<id>\t<owner/name>" for every pool workspace, optionally only for one repo.
# Workspaces whose config is broken are skipped by `devpod list` itself.
pool() {
  "$devpod" list --output json 2>/dev/null | jq -r --arg re "$pool_re" --arg repo "${1:-}" "
    .[] | select(.id | test(\$re)) | select(.source.gitRepository != null)
    | [.id, (.source.gitRepository | $norm_jq)]
    | select(\$repo == \"\" or .[1] == \$repo) | @tsv"
}

with_lock() {
  mkdir -p "$(dirname "$leases")"
  [ -s "$leases" ] || echo '{}' >"$leases"
  exec 9>"$leases.lock"
  flock -w 10 9 || die "could not lock $leases"
  "$@"
}

save() { # $1 = jq filter applied to the lease file, rest = jq args
  local filter=$1 tmp
  shift
  tmp=$(mktemp "$leases.XXXXXX")
  jq "$@" "$filter" "$leases" >"$tmp" && mv "$tmp" "$leases"
}

cmd_status() {
  local repo=$1 ws r all
  all=$(pool | cut -f1 | jq -R . | jq -s .)
  {
    printf 'WORKSPACE\tREPO\tSTATE\tTHREAD\tTICKET\tSINCE\tLINK\n'
    while IFS=$'\t' read -r ws r; do
      [ -n "$ws" ] || continue
      jq -r --arg ws "$ws" --arg r "$r" '
        if has($ws) then .[$ws] | [$ws, $r, "leased", .thread, .ticket, .claimedAt, (.link // "-")]
        else [$ws, $r, "free", "-", "-", "-", "-"] end | @tsv' "$leases"
    done < <(pool "$repo")
    # Leases on workspaces DevPod no longer lists (deleted or broken).
    jq -r --argjson live "$all" --arg repo "$repo" '
      to_entries[] | select(.key as $k | $live | index($k) | not)
      | select($repo == "" or .value.repo == $repo)
      | [.key, (.value.repo // "-"), "orphaned", .value.thread, .value.ticket, .value.claimedAt, (.value.link // "-")]
      | @tsv' "$leases"
  } | column -t -s $'\t'
}

cmd_claim() {
  local ws=$1 thread=$2 ticket=$3 link=$4 repo holder
  repo=$(pool | awk -F'\t' -v ws="$ws" '$1 == ws { print $2 }')
  [ -n "$repo" ] || die "$ws is not a pool workspace (id must match $pool_re and have a git source)" 2
  case $ticket in
    */*#*) [ "$(norm "${ticket%%#*}")" = "$repo" ] ||
             die "$ws serves $repo, not the ticket's repo ${ticket%%#*}" 2 ;;
    *) die "--ticket must be owner/name#N" ;;
  esac
  holder=$(jq -r --arg ws "$ws" '.[$ws].thread // empty' "$leases")
  if [ -n "$holder" ] && [ "$holder" != "$thread" ]; then
    die "$ws is held by thread $holder ($(jq -r --arg ws "$ws" '.[$ws].link // "-"' "$leases"))" 3
  fi
  # Re-claiming by the same thread keeps the original claimedAt and link.
  save '.[$ws] = ((.[$ws] // {claimedAt: (now | todate)})
         + {thread: $t, ticket: $k, repo: $r}
         + (if $l == "" then {} else {link: $l} end))' \
    --arg ws "$ws" --arg t "$thread" --arg k "$ticket" --arg l "$link" --arg r "$repo"
  echo "claimed $ws ($repo) for thread $thread ($ticket)"
}

cmd_release() {
  local ws=$1 thread=$2 force=$3 holder
  holder=$(jq -r --arg ws "$ws" '.[$ws].thread // empty' "$leases")
  [ -n "$holder" ] || { echo "$ws was not leased"; return 0; }
  if [ "$holder" != "$thread" ] && [ "$force" != 1 ]; then
    die "$ws is held by thread $holder, not $thread; pass --force only after checking that thread is settled with no open PRs" 3
  fi
  save 'del(.[$ws])' --arg ws "$ws"
  echo "released $ws (was held by $holder)"
}

[ $# -ge 1 ] || usage
command -v jq >/dev/null || die "jq is required"
command -v flock >/dev/null || die "flock is required"

sub=$1
shift
ws=""
repo=""
thread=${T3CODE_THREAD_ID:-}
ticket=""
link=""
force=0
while [ $# -gt 0 ]; do
  case $1 in
    --repo) repo=$(norm "${2:?}"); shift 2 ;;
    --thread) thread=${2:?}; shift 2 ;;
    --ticket) ticket=${2:?}; shift 2 ;;
    --link) link=${2:?}; shift 2 ;;
    --force) force=1; shift ;;
    -*) usage ;;
    *) [ -z "$ws" ] || usage; ws=$1; shift ;;
  esac
done

case $sub in
  status) with_lock cmd_status "$repo" ;;
  claim)
    [ -n "$ws" ] && [ -n "$ticket" ] || usage
    [ -n "$thread" ] || die "no thread id: set T3CODE_THREAD_ID or pass --thread"
    with_lock cmd_claim "$ws" "$thread" "$ticket" "$link" ;;
  release)
    [ -n "$ws" ] || usage
    [ -n "$thread" ] || [ "$force" = 1 ] || die "no thread id: set T3CODE_THREAD_ID or pass --thread"
    with_lock cmd_release "$ws" "$thread" "$force" ;;
  *) usage ;;
esac
