#!/bin/sh
# SessionStart injector for engineering-rules.md (variant C — see
# docs/hook-configuration-for-engineering-rules.md).
#
# Usage:
#   inject-rules.sh          plain text on stdout (Codex SessionStart:
#                            plain stdout becomes developer context)
#   inject-rules.sh cursor   JSON {"additional_context": "..."} on stdout
#                            (Cursor sessionStart)
#
# setup_ai_agents.sh symlinks this script into each agent's hooks dir.
# Resolve the rules file through that symlink (one level is enough: the
# setup script always creates absolute single-level links). Always exit 0:
# a missing rules file must never break session startup.

set -u

self=$0
link=$(readlink "$self" 2>/dev/null || true)
case "$link" in
  /*) self=$link ;;
  '') : ;; # not a symlink; $self is already the real path
  *) self=$(dirname "$self")/$link ;;
esac
rules=$(dirname "$self")/../engineering-rules.md

[ -f "$rules" ] || exit 0

case "${1:-plain}" in
  cursor)
    command -v python3 >/dev/null 2>&1 || exit 0
    python3 -c 'import json, sys; print(json.dumps({"additional_context": open(sys.argv[1]).read()}))' "$rules" 2>/dev/null || true
    ;;
  *)
    cat "$rules"
    ;;
esac

exit 0
