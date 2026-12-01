#!/usr/bin/env bash
# new-feature.sh <TICKET> "<title>"
#
# Lives in ~/.claude/skills/foreman/bin/ (the foreman skill). Feature state lives under
# $FOREMAN_ROOT (default ~/Razer-AI/sre/raid): features/<TICKET>/, .claude/settings.local.json.
#
# Scaffold sre/raid/features/<TICKET>/ with CONTRACT.md from the skill's template.
# Works for any ticket key (RAID-, AVA-, QAC-, …) and any set of repos. Add the repos
# afterwards with new-child.sh, one per repo. Prints the feature dir on stdout.
set -euo pipefail

SKILL="$(cd -P "$(dirname "$0")/.." && pwd)"     # foreman skill folder: templates/
ROOT="${FOREMAN_ROOT:-$HOME/Razer-AI/sre/raid}"  # features/, CLAUDE.md, .claude/settings.local.json
ticket="${1:?usage: new-feature.sh <TICKET> \"<title>\"}"
title="${2:?usage: new-feature.sh <TICKET> \"<title>\"}"
[[ "$ticket" =~ ^[A-Z][A-Z0-9]+-[0-9]+$ ]] || { echo "xx '$ticket' doesn't look like a Jira key" >&2; exit 2; }

dir="$ROOT/features/$ticket"
mkdir -p "$dir"
if [[ -e "$dir/CONTRACT.md" ]]; then
  echo "!! $dir/CONTRACT.md exists; leaving it alone" >&2
else
  python3 - "$SKILL/templates/CONTRACT.md" "$dir/CONTRACT.md" "$ticket" "$title" <<'PY'
import sys
src, dst, ticket, title = sys.argv[1:]
text = open(src).read().replace("{{TICKET}}", ticket).replace("{{TITLE}}", title)
open(dst, "w").write(text)
PY
  echo "ok $dir/CONTRACT.md" >&2
fi
echo "$dir"
