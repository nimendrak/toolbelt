#!/usr/bin/env bash
set -euo pipefail

SKILL="$(cd -P "$(dirname "$0")/.." && pwd)"
ROOT="${FOREMAN_ROOT:-$HOME/Razer-AI/sre/raid}"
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
