#!/usr/bin/env bash
# Print every unique line of every LIBRARIAN.md under a directory, for stock-library.
# Usage: librarian-lines.sh DIRECTORY
# Searches recursively. Skips .git and dependency or build folders: .devenv, .direnv,
# node_modules, vendor, .venv, dist, build, target. Blank lines and lines whose first
# non-blank character is # are left out. Lines are trimmed and printed once, in the
# order first seen.
# Requires: bash 4.4+, GNU find, awk.
# Exit codes: 0 success, 1 missing directory, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: librarian-lines.sh DIRECTORY" >&2
  exit 2
fi
dir=$1
if [[ ! -d ${dir} ]]; then
  printf '%s\n' "librarian-lines: No such directory: ${dir}" >&2
  exit 1
fi
mapfile -d '' files < <(
  find "${dir}" \( -type d \( -name .git -o -name '.devenv*' -o -name .direnv -o -name node_modules \
    -o -name vendor -o -name .venv -o -name dist -o -name build -o -name target \) -prune \) \
    -o -type f -name LIBRARIAN.md -print0 | sort -z
)
if [[ ${#files[@]} -eq 0 ]]; then
  exit 0
fi
awk '
  {
    line = $0
    sub(/\r$/, "", line)
    sub(/^[ \t]+/, "", line)
    sub(/[ \t]+$/, "", line)
    if (line == "" || line ~ /^#/) next
    if (!(line in seen)) {
      seen[line] = 1
      print line
    }
  }
' "${files[@]}"
