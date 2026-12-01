#!/usr/bin/env bash
set -euo pipefail

ROOT="${FOREMAN_ROOT:-$HOME/Razer-AI/sre/raid}"
ORCA="${ORCA_CLI_COMMAND:-orca}"
usage="usage: stop-child.sh <TICKET> <role>"
ticket="${1:?$usage}"; role="${2:?$usage}"
env_file="$ROOT/features/$ticket/.orca/$role.env"
[[ -f "$env_file" ]] || { echo "xx no $env_file: $role wasn't started with start-child.sh" >&2; exit 1; }
DISPATCH="$(sed -n 's/^DISPATCH=//p' "$env_file")"
TERMINAL="$(sed -n 's/^TERMINAL=//p' "$env_file")"
WORKTREE="$(sed -n 's/^WORKTREE=//p' "$env_file")"

"$ORCA" orchestration worker-abandon --dispatch "$DISPATCH" 2>&1 | grep -oE 'state=\S+' | head -1 | sed "s/^/.. $role $DISPATCH /" >&2 || true
"$ORCA" terminal close --terminal "$TERMINAL" 2>&1 | head -1 >&2 || true
if [[ -d "$WORKTREE" ]]; then
  n="$(git -C "$WORKTREE" status --porcelain | wc -l | tr -d ' ')"
  [[ "$n" == 0 ]] || echo "!! $WORKTREE has $n uncommitted change(s); left in place" >&2
fi
echo "STOPPED=$(date -u +%FT%TZ)" >> "$env_file"
echo "ok $role stopped" >&2
