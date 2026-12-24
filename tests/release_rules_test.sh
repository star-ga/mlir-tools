#!/usr/bin/env bash
# Tests of the release rules. Run: ./tests/release_rules_test.sh
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "${tmp:?}"' EXIT
failed=0

expect() { # expect STATUS NAME COMMAND...
  local want="$1" name="$2" got=0; shift 2
  "$@" >"$tmp/out" 2>&1 || got=$?
  if { [ "$want" = 0 ] && [ "$got" = 0 ]; } || { [ "$want" != 0 ] && [ "$got" != 0 ]; }; then
    echo "ok   $name"
  else
    echo "FAIL $name (status $got)"; sed 's/^/     /' "$tmp/out"; failed=1
  fi
}

workflow() { # workflow NAME PERMISSION ACTION
  mkdir -p "$tmp/$1"
  printf 'jobs:\n  one:\n    permissions:\n      contents: %s\n    steps:\n      - uses: %s\n' "$2" "$3" >"$tmp/$1/w.yml"
}
sha=0123456789abcdef0123456789abcdef01234567
workflow tag read actions/checkout@v7
workflow other-writes write "someone/tool@$sha"
workflow own-writes write "actions/checkout@$sha # v1"
workflow other-reads read "someone/tool@$sha"

expect 0 "the workflows of this repository follow the rules" "$root/scripts/check-workflows.sh"
expect 1 "an action named by a tag is refused" "$root/scripts/check-workflows.sh" "$tmp/tag"
expect 1 "another party's action in a job that writes is refused" "$root/scripts/check-workflows.sh" "$tmp/other-writes"
expect 0 "a pinned platform action may write" "$root/scripts/check-workflows.sh" "$tmp/own-writes"
expect 0 "a pinned action of another party may read" "$root/scripts/check-workflows.sh" "$tmp/other-reads"

git init -q "$tmp/repo"
git -C "$tmp/repo" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m one
git -C "$tmp/repo" tag llvmorg-1.0.0
expect 0 "a new tag may be released" "$root/scripts/check-tag-free.sh" "$tmp/repo" llvmorg-2.0.0
expect 1 "a tag that exists is not released again" "$root/scripts/check-tag-free.sh" "$tmp/repo" llvmorg-1.0.0
expect 1 "a repository that does not answer stops the release" "$root/scripts/check-tag-free.sh" "$tmp/absent" llvmorg-2.0.0
exit "$failed"
