#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/skills"

link_into() {
  local dest="$1" dir name target link
  mkdir -p "$dest"

  for dir in "$SRC"/*/; do
    [ -f "$dir/SKILL.md" ] || continue
    name="$(basename "$dir")"
    target="$SRC/$name"
    link="$dest/$name"

    if [ -L "$link" ]; then
      [ "$(readlink "$link")" = "$target" ] && continue
      echo "skip $name: $link already links to $(readlink "$link")" >&2
    elif [ -e "$link" ]; then
      echo "skip $name: $link exists and is not a symlink" >&2
    else
      ln -s "$target" "$link"
      echo "linked $name into $dest"
    fi
  done

  for link in "$dest"/*; do
    [ -L "$link" ] || continue
    case "$(readlink "$link")" in
      "$SRC"/*) [ -e "$link" ] || { rm "$link"; echo "pruned $(basename "$link") from $dest"; } ;;
    esac
  done
}

link_into "${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
link_into "${CODEX_SKILLS_DIR:-$HOME/.codex/skills}"
