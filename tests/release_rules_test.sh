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
  printf 'permissions:\n  contents: read\njobs:\n  one:\n    permissions:\n      contents: %s\n    steps:\n      - uses: %s\n' "$2" "$3" >"$tmp/$1/w.yml"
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

publish() { # publish NAME STEP...: a job that may write, with these run lines
  local name="$1"; shift
  mkdir -p "$tmp/$name"
  { printf 'permissions:\n  contents: read\njobs:\n  one:\n    permissions:\n      contents: write\n    steps:\n'; printf '      - run: %s\n' "$@"; } >"$tmp/$name/w.yml"
}
check='./scripts/check-tag-free.sh "$url" "$tag"'
publish unchecked 'gh release create "$tag" dist/*'
publish late 'gh release create "$tag" dist/*' "$check"
publish noted "true # $check" 'gh release create "$tag" dist/*'
publish checked "$check" 'gh release create "$tag" dist/*'
publish ignored "$check || true" 'gh release create "$tag" dist/*'
publish piped "$check | tee log" 'gh release create "$tag" dist/*'
publish named 'echo check-tag-free.sh' 'gh release create "$tag" dist/*'
expect 1 "a release with no tag check is refused" "$root/scripts/check-workflows.sh" "$tmp/unchecked"
expect 1 "a tag check after the release is refused" "$root/scripts/check-workflows.sh" "$tmp/late"
expect 1 "a tag check in a comment does not count" "$root/scripts/check-workflows.sh" "$tmp/noted"
expect 1 "a tag check whose failure does not count is refused" "$root/scripts/check-workflows.sh" "$tmp/ignored"
expect 1 "a tag check behind a pipe is refused" "$root/scripts/check-workflows.sh" "$tmp/piped"
expect 1 "the name of the tag check alone does not count" "$root/scripts/check-workflows.sh" "$tmp/named"
expect 0 "a release after the tag check passes" "$root/scripts/check-workflows.sh" "$tmp/checked"

edited() { # edited NAME SED_SCRIPT: the workflow that passes, with one change
  mkdir -p "$tmp/$1"; sed "$2" "$tmp/checked/w.yml" >"$tmp/$1/w.yml"
  if cmp -s "$tmp/$1/w.yml" "$tmp/checked/w.yml"; then echo "FAIL $1 changes nothing"; failed=1; fi
}
edited lenient 's/^    steps:/    continue-on-error: true\n    steps:/'
edited open '1,2d'
edited one-line "s|^      - run: ./scripts.*|&\n      - {uses: actions/checkout@v7}|"
edited one-line-write 's/^permissions:/permissions: {contents: write}\npermissions:/'
edited none '1,2c permissions: {}'
expect 1 "permissions in a one-line map are refused" "$root/scripts/check-workflows.sh" "$tmp/one-line-write"
expect 0 "an empty permissions map passes" "$root/scripts/check-workflows.sh" "$tmp/none"
expect 1 "a job whose failure does not count is refused" "$root/scripts/check-workflows.sh" "$tmp/lenient"
expect 1 "a workflow with no permissions block is refused" "$root/scripts/check-workflows.sh" "$tmp/open"
expect 1 "an action in a one-line map is refused" "$root/scripts/check-workflows.sh" "$tmp/one-line"

mkdir -p "$tmp/bare"
grep -v 'check-tag-free\.sh' "$root/.github/workflows/build-mlir.yml" >"$tmp/bare/build-mlir.yml"
expect 1 "the release workflow without its tag checks is refused" "$root/scripts/check-workflows.sh" "$tmp/bare"

mkdir -p "$tmp/no-early"
sed '0,/check-tag-free\.sh/{/check-tag-free\.sh/d}' "$root/.github/workflows/build-mlir.yml" >"$tmp/no-early/build-mlir.yml"
expect 1 "the release workflow without the tag check before its builds is refused" "$root/scripts/check-workflows.sh" "$tmp/no-early"

main_only() { # every job that may write or sign runs only for main
  [ "$(grep -c "^    if: inputs.release && inputs.platforms == 'all' && github.ref == 'refs/heads/main'$" "$1")" = "$(grep -cE '^    needs: \[plan, build' "$1")" ]
}
expect 0 "a release runs from main only" main_only "$root/.github/workflows/build-mlir.yml"
sed "0,/ && github.ref == 'refs.heads.main'/s///" "$root/.github/workflows/build-mlir.yml" >"$tmp/any-branch.yml"
expect 1 "a release from another branch is noticed" main_only "$tmp/any-branch.yml"

git init -q "$tmp/repo"
git -C "$tmp/repo" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m one
git -C "$tmp/repo" tag llvmorg-1.0.0
expect 0 "a new tag may be released" "$root/scripts/check-tag-free.sh" "$tmp/repo" llvmorg-2.0.0
expect 1 "a tag that exists is not released again" "$root/scripts/check-tag-free.sh" "$tmp/repo" llvmorg-1.0.0
expect 1 "a repository that does not answer stops the release" "$root/scripts/check-tag-free.sh" "$tmp/absent" llvmorg-2.0.0
exit "$failed"
