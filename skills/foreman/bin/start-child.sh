#!/usr/bin/env bash
# start-child.sh <TICKET> <role> [--model <bedrock-model-id>]
#
# Lives in ~/.claude/skills/foreman/bin/ (the foreman skill). Feature state lives under
# $FOREMAN_ROOT (default ~/Razer-AI/sre/raid): features/<TICKET>/, .claude/settings.local.json.
#
# Start a feature's child as an Orca worker running Claude on Bedrock (Sonnet), from the
# orchestrator session (Orca wakes that session when the worker reports).
#   - finds the role's worktree in CONTRACT.md (Split) and its brief-<role>.md
#   - refuses a brief whose "This round" / "Done when" are still placeholders
#   - checks the Bedrock SSO session (cbd would otherwise sit at a login prompt)
#   - makes sure Orca shows the worktree (main clone registered, external worktrees shown)
#   - opens an Orca terminal in the worktree running `cbd --model <model>`
#   - hands it the brief as an Orca task (worker-start --terminal) in the feature's Run
# Model: newest us.anthropic.claude-sonnet-* on Bedrock, unless --model is given.
# State: features/<TICKET>/.orca/run (the Run) and .orca/<role>.env (task, dispatch,
# terminal), read by stop-child.sh and by the orchestrator for `orchestration send`.
# Exits non-zero without retrying on any failure; worker-start failures leave the terminal.
set -euo pipefail

ROOT="${FOREMAN_ROOT:-$HOME/Razer-AI/sre/raid}"  # features/, CLAUDE.md, .claude/settings.local.json
ORCA="${ORCA_CLI_COMMAND:-orca}"
PROFILE="${BEDROCK_PROFILE:-bedrock}"
usage="usage: start-child.sh <TICKET> <role> [--model <bedrock-model-id>]"
ticket="${1:?$usage}"; role="${2:?$usage}"; shift 2
model=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --model) model="${2:?$usage}"; shift 2 ;;
    *) echo "xx $usage" >&2; exit 2 ;;
  esac
done
die() { echo "xx $*" >&2; exit 1; }

feature="$ROOT/features/$ticket"
contract="$feature/CONTRACT.md"
brief="$feature/brief-$role.md"
[[ -f "$contract" ]] || die "no $contract"
[[ -f "$brief" ]] || die "no $brief; run new-child.sh first"
grep -q '<!-- orchestrator:' "$brief" && die "fill in 'This round' and 'Done when' in $brief first"

# Worktree from the role's Split row: | role | repo | `path` | `branch` | owns |
# Only rows under "## Split" with a backticked path count (a STATUS-shaped row there doesn't).
wt_rel="$(awk -F'|' -v r="$role" '/^## /{split_=($0 ~ /^## Split/)}
  split_ && $2 ~ "^ *"r" *$" && $4 ~ /`/ {gsub(/[ `]/, "", $4); print $4; exit}' "$contract")"
[[ -n "$wt_rel" ]] || die "no '$role' row in the Split table of $contract"
case "$wt_rel" in /*) wt="$wt_rel" ;; *) wt="$ROOT/$wt_rel" ;; esac
[[ -d "$wt" ]] || die "worktree $wt is missing"
title="$(sed -n '1s/^# [^ ]* — //p' "$contract")"

state_dir="$feature/.orca"
mkdir -p "$state_dir"
env_file="$state_dir/$role.env"
if [[ -f "$env_file" ]]; then
  prev="$(sed -n 's/^DISPATCH=//p' "$env_file")"
  if [[ -n "$prev" ]] && "$ORCA" orchestration worker-show --dispatch "$prev" 2>/dev/null | grep -q 'liveness=live' \
     && ! "$ORCA" orchestration worker-show --dispatch "$prev" 2>/dev/null | grep -qE 'state=(abandoned|completed|failed|stopped)'; then
    die "$role already has a live worker ($prev). Send it work with: $ORCA orchestration send --to dispatch:$prev, or stop it with stop-child.sh"
  fi
fi

aws sts get-caller-identity --profile "$PROFILE" >/dev/null 2>&1 \
  || die "Bedrock SSO session for profile '$PROFILE' is missing or expired: run awsbd, then retry"

if [[ -z "$model" ]]; then
  model="$(aws bedrock list-inference-profiles --profile "$PROFILE" --region us-east-1 \
      --query 'inferenceProfileSummaries[].inferenceProfileId' --output text 2>/dev/null \
    | tr '\t' '\n' | python3 -c '
import re, sys
best = None
for line in sys.stdin:
    m = re.fullmatch(r"us\.anthropic\.claude-sonnet-([0-9-]+?)(-\d{8})?(-v\d+:\d+)?", line.strip())
    if not m:
        continue
    ver = tuple(int(x) for x in m.group(1).split("-") if x)
    if best is None or ver > best[0]:
        best = (ver, line.strip())
print(best[1] if best else "")')"
  [[ -n "$model" ]] || die "could not find a us.anthropic.claude-sonnet-* profile on Bedrock; pass --model"
fi

# Orca only manages worktrees of registered repos, and hides external ones unless shown.
main="$(dirname "$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir)")"
"$ORCA" repo show --repo "path:$main" --json >/dev/null 2>&1 \
  || "$ORCA" repo add --path "$main" --json >/dev/null || die "orca repo add $main failed"
"$ORCA" repo set --repo "path:$main" --external-worktree-visibility show --json >/dev/null \
  || die "orca repo set (external worktree visibility) failed for $main"
"$ORCA" worktree show --worktree "path:$wt" --json >/dev/null 2>&1 || die "Orca can't resolve $wt"

handle="$("$ORCA" terminal create --worktree "path:$wt" --title "$ticket $role" \
    --command "cbd --model $model" --json \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["result"]["terminal"]["handle"])')" \
  || die "orca terminal create failed in $wt"
echo ".. $role: terminal $handle running cbd --model $model" >&2
"$ORCA" terminal wait --terminal "$handle" --for tui-idle --timeout-ms 120000 --json >/dev/null 2>&1 \
  || echo "!! $role: Claude didn't reach idle within 2 min; starting the task anyway" >&2

run="$(cat "$state_dir/run" 2>/dev/null || true)"
out="$state_dir/$role.start.json"
"$ORCA" orchestration worker-start --environment local --terminal "$handle" --spec-file "$brief" \
  --task-title "$ticket $role: $title" ${run:+--run "$run"} --json > "$out" 2>&1 || true
read -r dispatch task newrun < <(python3 -c '
import json, sys
try:
    d = json.load(open(sys.argv[1])); r = d.get("result") or {}
except Exception:
    r = {}
print(r.get("dispatchId") or "-", r.get("taskId") or "-", r.get("runId") or "-")' "$out")
if [[ "$dispatch" == "-" ]]; then
  cat "$out" >&2
  die "worker-start failed for $role (terminal $handle left open). Don't rerun blindly: follow what the output above says"
fi
[[ -n "$run" ]] || { run="$newrun"; echo "$run" > "$state_dir/run"; }
printf 'RUN=%s\nTASK=%s\nDISPATCH=%s\nTERMINAL=%s\nWORKTREE=%s\nMODEL=%s\n' \
  "$run" "$task" "$dispatch" "$handle" "$wt" "$model" > "$env_file"
echo "ok $role → dispatch $dispatch (task $task, run $run) in $wt" >&2
echo "$dispatch"
