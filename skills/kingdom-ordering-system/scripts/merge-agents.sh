#!/usr/bin/env bash
# Merge every AGENTS.md under a directory into one text, root first, then by path.
# Usage: merge-agents.sh DIRECTORY
# Prints each file under a header naming its path relative to DIRECTORY.
# Files with identical content are printed once; the header names the first path
# and how many more copies there are.
# Skips .git, .direnv and .devenv directories, and files that are empty or only whitespace.
# Reads a symlinked AGENTS.md file; does not descend into a symlinked directory.
# Requires: bash 4.4+, find, sort, sha256sum, tr, cut, tail, mktemp.
# Exit codes: 0 success, 1 missing directory or unreadable AGENTS.md, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
export LC_ALL=C
if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: merge-agents.sh DIRECTORY" >&2
  exit 2
fi
root=${1%/}
if [[ ! -d ${root} ]]; then
  printf '%s\n' "merge-agents: No such directory: $1" >&2
  exit 1
fi
cd -- "${root}"

# Sorted records: a 6-digit depth, then the path, NUL-terminated.
sorted=$(mktemp)
trap 'rm -f -- "${sorted}"' EXIT
find . \( -name .git -o -name .direnv -o -name .devenv \) -prune -o \( -type f -o -type l \) -name AGENTS.md -print0 \
                                                                                                                     | while IFS= read -r -d '' f; do
    [[ -e ${f} ]] || {
      printf '%s\n' "merge-agents: Broken symlink: ${f#./}" >&2
      continue
    }
    [[ -r ${f} ]] || {
      printf '%s\n' "merge-agents: Unreadable: ${f#./}" >&2
      exit 1
    }
    f=${f#./}
    [[ -n $(tr -d '[:space:]' < "${f}") ]] || continue
    depth=${f//[^\/]/}
    printf '%06d%s\0' "${#depth}" "${f}"
  done | sort -z > "${sorted}"

declare -A copies=()
paths=()
sums=()
while IFS= read -r -d '' rec; do
  f=${rec:6}
  sum=$(sha256sum < "${f}" | cut -d' ' -f1)
  if [[ -n ${copies[${sum}]+x} ]]; then
    copies[${sum}]=$((copies[${sum}] + 1))
  else
    copies[${sum}]=0
    paths+=("${f}")
    sums+=("${sum}")
  fi
done < "${sorted}"

if [[ ${#paths[@]} -eq 0 ]]; then
  printf '%s\n' "No AGENTS.md with content under ${root}"
  exit 0
fi

for i in "${!paths[@]}"; do
  f=${paths[${i}]}
  n=${copies[${sums[${i}]}]}
  if [[ ${n} -gt 0 ]]; then
    printf '===== %s (+%s identical) =====\n' "${f}" "${n}"
  else
    printf '===== %s =====\n' "${f}"
  fi
  cat -- "${f}"
  [[ -z $(tail -c 1 -- "${f}") ]] || printf '\n'
  printf '\n'
done
