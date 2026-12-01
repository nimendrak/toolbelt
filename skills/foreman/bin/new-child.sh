#!/usr/bin/env bash
# new-child.sh <TICKET> <role> <repo-dir> [branch]
#
# Lives in ~/.claude/skills/foreman/bin/ (the foreman skill). Feature state lives under
# $FOREMAN_ROOT (default ~/Razer-AI/sre/raid): features/<TICKET>/, .claude/settings.local.json.
#
# Add one repo to a feature as a child session. Works with any git repo on disk.
#   - fetches origin and cuts <branch> from the remote's default branch (never local main)
#   - puts the worktree inside the repo at <repo>/.worktrees/<branch basename>, where Orca's
#     sidebar shows it (Orca hides <repo>/.claude/worktrees). A repo outside sre/raid gets
#     sre/raid/features/<TICKET>/<repo-name> instead, so the child still loads sre/raid/CLAUDE.md
#   - adds .worktrees/ to the clone's .git/info/exclude (local only, nothing committed)
#   - links sre/raid/.claude/settings.local.json into it (same permissions and hooks)
#   - adds the role's rows to CONTRACT.md (Split, STATUS) and writes brief-<role>.md
# Prints the worktree path on stdout (last line).
#
# role:   free-form and short, e.g. be, fe, infra, deploy, chart, engine
# branch: default feature/<TICKET>-<role>. Pass the repo's own convention when it has one.
# Run new-feature.sh first. Start the child afterwards with start-child.sh (an Orca worker).
set -euo pipefail

SKILL="$(cd -P "$(dirname "$0")/.." && pwd)"     # foreman skill folder: templates/
ROOT="${FOREMAN_ROOT:-$HOME/Razer-AI/sre/raid}"  # features/, CLAUDE.md, .claude/settings.local.json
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
