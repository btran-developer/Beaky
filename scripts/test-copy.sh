#!/bin/bash
# Keeps every test version of Beaky in one folder, beaky-tests, so they are easy to find and to clean up.
#
#   scripts/test-copy.sh                   lists the test versions, their size and whether one is running
#   scripts/test-copy.sh <name> [branch]   makes beaky-tests/<name>, a fresh clone, from main unless you name a branch
#   scripts/test-copy.sh --check           fails if this copy is a test version in the wrong place. build.sh runs it
#
# It never deletes anything. To clean up, quit the Beaky you started from a folder and put that folder in the Trash.
set -euo pipefail
cd "$(dirname "$0")/.."
stop() { echo "$1" >&2; exit 1; }
here="$PWD" parent="$(dirname "$PWD")"
# This may itself be a test version. Then its neighbors are the others.
if [[ "$(basename "$parent")" == beaky-tests ]]; then tests="$parent"; else tests="$parent/beaky-tests"; fi

case "${1:-}" in
--check)
  if [[ "$(basename "$here")" == beaky-* && "$parent" != "$tests" ]]; then
    stop "This is a test version outside beaky-tests. Move $here into $tests, or make a new one with scripts/test-copy.sh <name>."
  fi ;;
"")
  [[ -d "$tests" ]] || stop "There are no test versions yet. They go in $tests."
  echo "Test versions in $tests"
  for folder in "$tests"/*/; do
    [[ -d "$folder" ]] || continue
    folder="${folder%/}" note=""
    if ps -axo command= | grep -F "$folder/" | grep -q "/Contents/MacOS/Beaky"; then note="  running now"; fi
    printf '%6s  %s%s\n' "$(du -sh "$folder" | cut -f1)" "$(basename "$folder")" "$note"
  done ;;
-*) stop "Use a name, --check or nothing." ;;
*)
  [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || stop "Use only letters, numbers, dots and dashes in the name."
  [[ ! -e "$tests/$1" ]] || stop "$tests/$1 is already there. Pick another name."
  from=$(git remote get-url origin 2>/dev/null) || stop "This folder is not a clone, so there is nothing to copy from."
  mkdir -p "$tests"
  git clone --quiet --branch "${2:-main}" "$from" "$tests/$1"
  echo "Made $tests/$1. Build it with scripts/build.sh in that folder." ;;
esac
