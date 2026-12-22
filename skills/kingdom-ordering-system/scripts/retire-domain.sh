#!/usr/bin/env bash
# Retire one domain folder: move it into the kos-root's retired folder (map-domains Retire, Merge, Split).
# Usage: retire-domain.sh KOS-ROOT DOMAIN
# Creates "<kos-root>-retired" beside the kos-root if missing, then moves the domain folder into it.
# Empty the domain and move its regions first, as map-domains says. If the retired folder already
# holds that name, the moved folder gets a suffix: <name>.2, <name>.3, and so on.
# Prints the retired folder's path.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing domain, 2 bad usage or bad path.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: retire-domain.sh KOS-ROOT DOMAIN" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

kos_root "$1"
kos_rel "$2"
domain_exists "${rel}"
retired=${root}-retired
mkdir -p "${retired}"
name=$(basename "${rel}")
dest=${retired}/${name}
n=2
while [[ -e ${dest} ]]; do
  dest=${retired}/${name}.${n}
  n=$((n + 1))
done
mv "${root}/${rel}" "${dest}"
printf '%s\n' "${dest}"
