#!/usr/bin/env bash
# Succeeds only when the repository answers and has no such tag, so a published release is never written again.
# Usage: check-tag-free.sh REPOSITORY_URL TAG
set -uo pipefail
repo="${1:?repository}" tag="${2:?tag}"
git ls-remote --exit-code --tags "$repo" "refs/tags/$tag" >/dev/null
status=$?
case "$status" in
  2) exit 0 ;;
  0) echo "the tag $tag exists already; a published release is not changed"; exit 1 ;;
  *) echo "cannot read the tags of $repo (status $status)"; exit 1 ;;
esac
