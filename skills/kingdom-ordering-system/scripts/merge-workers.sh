#!/usr/bin/env bash
# Merge one domain's WORKERS.md entries into another WORKERS.md (map-domains Merge, and Move).
# Usage: merge-workers.sh SRC-WORKERS DST-WORKERS
# Appends each entry of SRC-WORKERS to DST-WORKERS, skipping entries whose "## " heading DST-WORKERS
# already has. An entry is its "## " heading and the lines after it up to the next "## " heading.
# Text before the first "## " heading in SRC-WORKERS is not copied. DST-WORKERS is created if missing.
# SRC-WORKERS is left as it is; a missing SRC-WORKERS does nothing.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: merge-workers.sh SRC-WORKERS DST-WORKERS" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

[[ ! -e $1 || -f $1 ]] || fail "Not a file: $1"
[[ ! -e $2 || -f $2 ]] || fail "Not a file: $2"
[[ $(readlink -f "$1") != $(readlink -f "$2") ]] || fail "Source and destination are the same file"
merge_workers "$1" "$2"
