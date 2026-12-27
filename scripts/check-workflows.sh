#!/usr/bin/env bash
# Rules for the workflow files:
#   1. every action is named by a full commit id;
#   2. a job that may write or sign runs only actions of the platform owner (actions/*);
#   3. a job that makes a release asks first, with check-tag-free.sh, whether the tag is free. When other jobs run before it,
#      the first job of the file asks too, so that a release that will be refused does not start the long builds;
#   4. a failure of a step counts: no continue-on-error, and nothing chained to the tag check;
#   5. each file has a permissions block for all its jobs. One-line maps are refused, because these rules read line by line.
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
    if (job != "" && jobs == 1) first_checked = checked
    job = ""; writes = 0; foreign = ""; checked = 0
  }
  function close_file() {
    close_job()
    if (file != "" && !top_permissions) { print file ": no permissions block for the whole file"; bad = 1 }
    if (releases && jobs > 1 && !first_checked) { print file ": the first job does not check the tag of the release"; bad = 1 }
    in_jobs = 0; top_writes = 0; top_permissions = 0; jobs = 0; releases = 0; first_checked = 0; file = FILENAME
  }
  FNR == 1 { close_file() }
  /^[[:space:]]*#/ { next }
  /^permissions:/ { top_permissions = 1 }
  /^jobs:/ { in_jobs = 1; next }
  !in_jobs && /:[[:space:]]*write(-all)?([[:space:]]|$)/ { top_writes = 1 }
  in_jobs && /^  [A-Za-z0-9_-]+:/ { close_job(); jobs++; job = $1; sub(/:$/, "", job); FILENAME_OF_JOB = FILENAME }
  in_jobs && /:[[:space:]]*write(-all)?([[:space:]]|$)/ { writes = 1 }
  { code = $0; sub(/[[:space:]]#.*/, "", code) }
  code ~ /^[[:space:]]*(-[[:space:]]+)?(permissions|uses):[[:space:]]*[{][^}]*[a-z]/ || code ~ /[{][^}]*uses:/ { print FILENAME ":" FNR ": a one-line map"; bad = 1 }
  code ~ /continue-on-error:/ { print FILENAME ":" FNR ": a step whose failure does not count"; bad = 1 }
  code ~ /check-tag-free\.sh/ && code ~ /[|&]/ { print FILENAME ":" FNR ": a tag check whose failure does not count"; bad = 1 }
  code ~ /^[[:space:]]*(-[[:space:]]+)?(run:[[:space:]]*)?\.\/scripts\/check-tag-free\.sh/ { checked = 1 }
  code ~ /gh[[:space:]]+release[[:space:]]+create/ { releases = 1 }
  code ~ /gh[[:space:]]+release[[:space:]]+create/ && !checked { print FILENAME ":" FNR ": a release with no tag check before it"; bad = 1 }
  /^[[:space:]]*(-[[:space:]]+)?uses:/ {
    ref = $0; sub(/^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*/, "", ref); sub(/[[:space:]].*$/, "", ref)
    if (ref ~ /^\.\//) next
    n = split(ref, part, "@")
    if (n != 2 || length(part[2]) != 40 || part[2] !~ /^[0-9a-f]+$/) { print FILENAME ":" FNR ": not a commit id: " ref; bad = 1 }
    if (ref !~ /^actions\//) foreign = ref
  }
  END { close_file(); exit bad }
' "${files[@]}"
