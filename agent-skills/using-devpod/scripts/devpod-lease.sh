#!/usr/bin/env bash
# Lease registry for DevPod sandbox workspaces shared by parallel agent sessions
# (T3 threads, Claude Code, Cursor, OpenCode, Codex, ...).
#
#   devpod-lease.sh status  [--repo <owner/name>]
#   devpod-lease.sh claim   <workspace> --ticket <owner/name#N> [--link <text>] [--holder <id>]
#   devpod-lease.sh pr      <workspace> <pr-url> [--holder <id>]
#   devpod-lease.sh check   [--repo <owner/name>]
#   devpod-lease.sh release <workspace> [--holder <id>] [--force]
#
# A repo's pool is every workspace DevPod can load whose id contains "-sandbox-"
# and whose git source is that repo. --repo takes owner/name or a clone URL.
# The holder id is --holder, else $DEVPOD_LEASE_HOLDER, else $T3CODE_THREAD_ID
# (inside T3 Code). `check` asks `gh` for the state of each lease's PRs.
# Leases live in one JSON file guarded by flock, so two claims cannot both win.
#
# Env overrides (mainly for tests):
#   DEVPOD_LEASES_FILE   lease file (default ~/.devpod/leases.json)
#   DEVPOD_LEASE_POOL    ERE that pool workspace ids must match (default -sandbox-)
#   DEVPOD_BIN, GH_BIN   devpod and gh binaries
#
# Exit codes: 0 ok, 1 usage/runtime error, 2 workspace not in the pool, 3 held by another holder.
set -euo pipefail

leases=${DEVPOD_LEASES_FILE:-$HOME/.devpod/leases.json}
pool_re=${DEVPOD_LEASE_POOL:--sandbox-}
devpod=${DEVPOD_BIN:-devpod}
gh=${GH_BIN:-gh}

die() { echo "devpod-lease: $1" >&2; exit "${2:-1}"; }

usage() { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }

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

holder_of() { jq -r --arg ws "$1" '.[$ws].holder // .[$ws].thread // empty' "$leases"; }

# Rows: workspace repo state holder kind ticket since prs link
rows() {
  local repo=$1 ws r all
  all=$(pool | cut -f1 | jq -R . | jq -s .)
  while IFS=$'\t' read -r ws r; do
    [ -n "$ws" ] || continue
    jq -r --arg ws "$ws" --arg r "$r" '
      if has($ws) then .[$ws] | [$ws, $r, "leased", (.holder // .thread), (.kind // "t3"), .ticket, .claimedAt,
        ((.prs // []) | if length == 0 then "-" else join(",") end), (.link // "-")]
      else [$ws, $r, "free", "-", "-", "-", "-", "-", "-"] end | @tsv' "$leases"
  done < <(pool "$repo")
  # Leases on workspaces DevPod no longer lists (deleted or broken).
  jq -r --argjson live "$all" --arg repo "$repo" '
    to_entries[] | select(.key as $k | $live | index($k) | not)
    | select($repo == "" or .value.repo == $repo)
    | .value as $v | [.key, ($v.repo // "-"), "orphaned", ($v.holder // $v.thread), ($v.kind // "t3"), $v.ticket,
      $v.claimedAt, (($v.prs // []) | if length == 0 then "-" else join(",") end), ($v.link // "-")]
    | @tsv' "$leases"
}

cmd_status() {
  { printf 'WORKSPACE\tREPO\tSTATE\tHOLDER\tKIND\tTICKET\tSINCE\tPRS\tLINK\n'; rows "$1"; } | column -t -s $'\t'
}

# One line per leased workspace: workspace holder kind since prs verdict.
# verdict: done (has PRs, all merged/closed), open (a PR is open), no-prs, unknown (gh failed).
cmd_check() {
  local ws r state holder kind ticket since prs link verdict url s
  {
    printf 'WORKSPACE\tHOLDER\tKIND\tSINCE\tPRS\tVERDICT\n'
    while IFS=$'\t' read -r ws r state holder kind ticket since prs link; do
      [ "$state" = free ] && continue
      verdict=no-prs
      if [ "$prs" != - ]; then
        verdict=done
        for url in ${prs//,/ }; do
          s=$("$gh" pr view "$url" --json state -q .state 2>/dev/null) || { verdict=unknown; break; }
          [ "$s" = OPEN ] && verdict=open
        done
      fi
      printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$ws" "$holder" "$kind" "$since" "$prs" "$verdict"
    done < <(rows "$1")
  } | column -t -s $'\t'
}

cmd_claim() {
  local ws=$1 holder=$2 kind=$3 ticket=$4 link=$5 repo cur
  repo=$(pool | awk -F'\t' -v ws="$ws" '$1 == ws { print $2 }')
  [ -n "$repo" ] || die "$ws is not a pool workspace (id must match $pool_re and have a git source)" 2
  case $ticket in
    */*#*) [ "$(norm "${ticket%%#*}")" = "$repo" ] ||
             die "$ws serves $repo, not the ticket's repo ${ticket%%#*}" 2 ;;
    *) die "--ticket must be owner/name#N" ;;
  esac
  cur=$(holder_of "$ws")
  if [ -n "$cur" ] && [ "$cur" != "$holder" ]; then
    die "$ws is held by $cur ($(jq -r --arg ws "$ws" '.[$ws].link // "-"' "$leases"))" 3
  fi
  # Re-claiming by the same holder keeps claimedAt, PRs and link.
  save '.[$ws] = ((.[$ws] // {claimedAt: (now | todate), prs: []}) | del(.thread)
         + {holder: $h, kind: $kd, ticket: $k, repo: $r}
         + (if $l == "" then {} else {link: $l} end))' \
    --arg ws "$ws" --arg h "$holder" --arg kd "$kind" --arg k "$ticket" --arg l "$link" --arg r "$repo"
  echo "claimed $ws ($repo) for $holder ($ticket)"
}

cmd_pr() {
  local ws=$1 holder=$2 url=$3 cur
  cur=$(holder_of "$ws")
  [ "$cur" = "$holder" ] || die "$ws is held by ${cur:-nobody}, not $holder" 3
  save '.[$ws].prs = ((.[$ws].prs // []) + [$u] | unique)' --arg ws "$ws" --arg u "$url"
  echo "recorded $url on $ws"
}

cmd_release() {
  local ws=$1 holder=$2 force=$3 cur
  cur=$(holder_of "$ws")
  [ -n "$cur" ] || { echo "$ws was not leased"; return 0; }
  if [ "$cur" != "$holder" ] && [ "$force" != 1 ]; then
    die "$ws is held by $cur, not $holder; pass --force only after the skill's finished-lease check" 3
  fi
  save 'del(.[$ws])' --arg ws "$ws"
  echo "released $ws (was held by $cur)"
}

[ $# -ge 1 ] || usage
command -v jq >/dev/null || die "jq is required"
command -v flock >/dev/null || die "flock is required"

sub=$1
shift
args=()
repo=""
holder=${DEVPOD_LEASE_HOLDER:-${T3CODE_THREAD_ID:-}}
ticket=""
link=""
force=0
while [ $# -gt 0 ]; do
  case $1 in
    --repo) repo=$(norm "${2:?}"); shift 2 ;;
    --holder|--thread) holder=${2:?}; shift 2 ;;
    --ticket) ticket=${2:?}; shift 2 ;;
    --link) link=${2:?}; shift 2 ;;
    --force) force=1; shift ;;
    -*) usage ;;
    *) args+=("$1"); shift ;;
  esac
done
kind=agent
[ -n "${T3CODE_THREAD_ID:-}" ] && [ "$holder" = "$T3CODE_THREAD_ID" ] && kind=t3
need_holder() { [ -n "$holder" ] || die "no holder id: pass --holder, or set DEVPOD_LEASE_HOLDER or T3CODE_THREAD_ID"; }

case $sub in
  status) [ ${#args[@]} -eq 0 ] || usage; with_lock cmd_status "$repo" ;;
  check)
    [ ${#args[@]} -eq 0 ] || usage
    command -v "$gh" >/dev/null || die "gh is required for check"
    # No lock: writes replace the file atomically, and gh calls can be slow.
    [ -s "$leases" ] || { echo "no leases"; exit 0; }
    cmd_check "$repo" ;;
  claim)
    [ ${#args[@]} -eq 1 ] && [ -n "$ticket" ] || usage
    need_holder
    with_lock cmd_claim "${args[0]}" "$holder" "$kind" "$ticket" "$link" ;;
  pr)
    [ ${#args[@]} -eq 2 ] || usage
    need_holder
    with_lock cmd_pr "${args[0]}" "$holder" "${args[1]}" ;;
  release)
    [ ${#args[@]} -eq 1 ] || usage
    [ "$force" = 1 ] || need_holder
    with_lock cmd_release "${args[0]}" "$holder" "$force" ;;
  *) usage ;;
esac
