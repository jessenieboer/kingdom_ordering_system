#!/usr/bin/env bash
# Show the domain hierarchy: every kingdom and region folder under the kos-root, nested, skipping inbox/ and hidden folders.
# Usage: show-domains.sh KOS-ROOT
# Prints each domain's folder name, indented two spaces per level, parents before children, siblings sorted.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing kos-root, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: show-domains.sh KOS-ROOT" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

kos_root "$1"
show() {
  local dir=$1 depth=$2 child name
  local -a children=()
  while IFS= read -r -d '' child; do
    children+=("${child}")
  done < <(find "${dir}" -mindepth 1 -maxdepth 1 -type d ! -name '.*' ! -name '*-retired' -print0 | sort -z)
  for child in "${children[@]}"; do
    name=$(basename "${child}")
    if [[ ${depth} -eq 0 && ${name} == inbox ]]; then continue; fi
    printf '%*s%s\n' $((depth * 2)) '' "${name}"
    show "${child}" $((depth + 1))
  done
}
show "${root}" 0
