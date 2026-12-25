#!/usr/bin/env bash
# Rules for the workflow files:
#   1. every action is named by a full commit id;
#   2. a job that may write or sign runs only actions of the platform owner (actions/*);
#   3. a job that makes a release asks first, with check-tag-free.sh, whether the tag is free.
# Usage: check-workflows.sh [DIR]
set -euo pipefail
dir="${1:-$(dirname "$0")/../.github/workflows}"
shopt -s nullglob
files=("$dir"/*.yml "$dir"/*.yaml)
[ "${#files[@]}" -gt 0 ] || { echo "no workflow file in $dir"; exit 1; }
awk '
  function close_job() {
    if (job != "" && (writes || top_writes) && foreign != "") {
      print FILENAME_OF_JOB ": job " job " may write and runs " foreign; bad = 1
    }
    job = ""; writes = 0; foreign = ""; checked = 0
  }
  FNR == 1 { close_job(); in_jobs = 0; top_writes = 0 }
  /^[[:space:]]*#/ { next }
  /^jobs:/ { in_jobs = 1; next }
  !in_jobs && /:[[:space:]]*write(-all)?([[:space:]]|$)/ { top_writes = 1 }
  in_jobs && /^  [A-Za-z0-9_-]+:/ { close_job(); job = $1; sub(/:$/, "", job); FILENAME_OF_JOB = FILENAME }
  in_jobs && /:[[:space:]]*write(-all)?([[:space:]]|$)/ { writes = 1 }
  { code = $0; sub(/[[:space:]]#.*/, "", code) }
  code ~ /check-tag-free\.sh/ { checked = 1 }
  code ~ /gh[[:space:]]+release[[:space:]]+create/ && !checked { print FILENAME ":" FNR ": a release with no tag check before it"; bad = 1 }
  /^[[:space:]]*(-[[:space:]]+)?uses:/ {
    ref = $0; sub(/^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*/, "", ref); sub(/[[:space:]].*$/, "", ref)
    if (ref ~ /^\.\//) next
    n = split(ref, part, "@")
    if (n != 2 || length(part[2]) != 40 || part[2] !~ /^[0-9a-f]+$/) { print FILENAME ":" FNR ": not a commit id: " ref; bad = 1 }
    if (ref !~ /^actions\//) foreign = ref
  }
  END { close_job(); exit bad }
' "${files[@]}"
