#!/usr/bin/env bash
# Symlink every skill in ./skills into ~/.claude/skills.
# Idempotent: links missing skills, prunes dangling links that point back
# into this repo, and never overwrites a real dir or a foreign symlink.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/skills"
DEST="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"

mkdir -p "$DEST"

for dir in "$SRC"/*/; do
  [ -f "$dir/SKILL.md" ] || continue
  name="$(basename "$dir")"
  target="$SRC/$name"
  link="$DEST/$name"

  if [ -L "$link" ]; then
    [ "$(readlink "$link")" = "$target" ] && continue
    echo "skip $name: $link already links to $(readlink "$link")" >&2
  elif [ -e "$link" ]; then
    echo "skip $name: $link exists and is not a symlink" >&2
  else
    ln -s "$target" "$link"
    echo "linked $name"
  fi
done

# Prune links whose skill was removed or renamed in this repo.
for link in "$DEST"/*; do
  [ -L "$link" ] || continue
  case "$(readlink "$link")" in
    "$SRC"/*) [ -e "$link" ] || { rm "$link"; echo "pruned $(basename "$link")"; } ;;
  esac
done
