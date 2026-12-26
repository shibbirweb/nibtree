#!/bin/sh
# Builds the two demos the screen pictures are taken of (native/scenes): "clean demo" with everyday changes in a few
# repositories, and "messy demo" (make-messy-demo.sh). Every commit has the same date, so "2 days ago" says the same in
# pictures taken on another day or machine.
#
# Usage: native/scripts/make-demos.sh <target-dir>

set -eu

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <target-dir>" >&2
  exit 2
fi
mkdir -p "$1"
target=$(cd "$1" && pwd -P)
scripts=$(cd "$(dirname "$0")" && pwd -P)
date='2026-01-15T10:00:00+0000'

GIT_AUTHOR_DATE="$date" GIT_COMMITTER_DATE="$date" \
  bash "$scripts/../../scripts/make-workspace-demo.sh" "$target/clean demo" >/dev/null
sh "$scripts/make-messy-demo.sh" "$target/messy demo" >/dev/null

find "$target" -name .git -prune | while IFS= read -r git_dir; do
  repo=$(dirname "$git_dir")
  other=$(git -C "$repo" log --all --format='%at %ct' 2>/dev/null | grep -vcx '1768471200 1768471200' || true)
  if [ "$other" != 0 ]; then
    echo "$other commits of $repo have another date" >&2
    exit 1
  fi
done
echo "Created the demos in $target"
