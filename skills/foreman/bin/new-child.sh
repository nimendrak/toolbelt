#!/usr/bin/env bash
set -euo pipefail

SKILL="$(cd -P "$(dirname "$0")/.." && pwd)"
ROOT="${FOREMAN_ROOT:-$HOME/Razer-AI/sre/raid}"
usage="usage: new-child.sh <TICKET> <role> <repo-dir> [branch]"
ticket="${1:?$usage}"; role="${2:?$usage}"; repo="${3:?$usage}"
branch="${4:-feature/${ticket}-${role}}"

[[ "$role" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "xx role '$role': use lowercase like be, fe, infra" >&2; exit 2; }
feature="$ROOT/features/$ticket"
[[ -f "$feature/CONTRACT.md" ]] || { echo "xx no $feature/CONTRACT.md; run new-feature.sh $ticket \"<title>\" first" >&2; exit 2; }
repo="$(cd "$repo" && pwd)"
[[ -d "$repo/.git" ]] || { echo "xx $repo is not a repo's main checkout (pass the clone, not a worktree)" >&2; exit 2; }
name="$(basename "$repo")"
case "$repo/" in
  "$ROOT"/*) wt="$repo/.worktrees/${branch##*/}"
             mkdir -p "$repo/.worktrees"
             ex="$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)/info/exclude"
             git -C "$repo" check-ignore -q .worktrees/x || echo '.worktrees/' >> "$ex" ;;
  *)         wt="$feature/$name" ;;
esac

if [[ -e "$wt" ]]; then
  echo "!! $wt already exists; reusing it" >&2
else
  git -C "$repo" fetch -q origin
  base="$(git -C "$repo" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  [[ -n "$base" ]] || base="$(git -C "$repo" show-ref -q --verify refs/remotes/origin/main && echo origin/main || echo origin/master)"
  if git -C "$repo" show-ref -q --verify "refs/heads/$branch"; then
    echo "!! local branch $branch exists; checking it out as-is" >&2
    git -C "$repo" worktree add -q "$wt" "$branch"
  elif git -C "$repo" show-ref -q --verify "refs/remotes/origin/$branch"; then
    git -C "$repo" worktree add -q --track -b "$branch" "$wt" "origin/$branch"
  else
    git -C "$repo" worktree add -q --no-track -b "$branch" "$wt" "$base"
  fi
fi

mkdir -p "$wt/.claude"
[[ -e "$wt/.claude/settings.local.json" ]] || ln -s "$ROOT/.claude/settings.local.json" "$wt/.claude/settings.local.json"
exclude="$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir)/info/exclude"
grep -qxF '.claude/settings.local.json' "$exclude" 2>/dev/null || echo '.claude/settings.local.json' >> "$exclude"

base_ref="$(git -C "$wt" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
python3 - "$SKILL" "$ROOT/.claude" "$feature" "$ticket" "$role" "$name" "$wt" "$branch" "$base_ref" <<'PY'
import os, re, sys
skill, hub, feature, ticket, role, repo, wt, branch, base = sys.argv[1:]
contract = os.path.join(feature, "CONTRACT.md")
text = open(contract).read()
title = (re.match(r"# \S+ — (.*)", text) or [None, "<title>"])[1]
rel = os.path.relpath(wt, os.path.dirname(os.path.dirname(feature)))
split = f"| {role} | {repo} | `{rel}` | `{branch}` | <what {role} owns> |"
status = f"| {role} | not started | | | |"
if f"| {role} | {repo} |" not in text:
    text = text.replace("<!-- split-rows -->", split + "\n<!-- split-rows -->")
    text = text.replace("<!-- status-rows -->", status + "\n<!-- status-rows -->")
    open(contract, "w").write(text)
brief = os.path.join(feature, f"brief-{role}.md")
if not os.path.exists(brief):
    t = open(os.path.join(skill, "templates", "CHILD-BRIEF.md")).read()
    for k, v in {"TICKET": ticket, "TITLE": title, "ROLE": role, "REPO": repo, "WORKTREE": wt,
                 "BRANCH": branch, "BASE": base, "FEATURE_DIR": feature, "HUB": hub}.items():
        t = t.replace("{{" + k + "}}", v)
    open(brief, "w").write(t)
PY

echo "ok $role → $wt  [$(git -C "$wt" branch --show-current) from $(git -C "$wt" log -1 --format=%h)]" >&2
echo "   brief: $feature/brief-$role.md (fill in 'This round' and 'Done when')" >&2
echo "$wt"
