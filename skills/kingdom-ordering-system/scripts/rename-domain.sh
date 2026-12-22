#!/usr/bin/env bash
# Rename one domain folder and its benefits and archive files (map-domains Rename).
# Usage: rename-domain.sh KOS-ROOT DOMAIN NEW-NAME
# NEW-NAME is a folder name, not a path. Renames the folder, and its <domain name>.org and
# <domain name>.org_archive to the new name. Fails if NEW-NAME already exists beside it.
# Prints the domain's new path.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing domain or name taken, 2 bad usage or bad name.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: rename-domain.sh KOS-ROOT DOMAIN NEW-NAME" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

kos_root "$1"
kos_rel "$2"
new=$3
[[ -n ${new} && ${new} != */* && ${new} != . && ${new} != .. ]] || fail "NEW-NAME must be a folder name: ${new}" 2
[[ ${new} != inbox ]] || fail "inbox is not a domain name" 2
domain_exists "${rel}"
oldname=$(basename "${rel}")
parent=$(dirname "${rel}")
if [[ ${parent} == . ]]; then newrel=${new}; else newrel=${parent}/${new}; fi
if [[ ${new} == "${oldname}" ]]; then printf '%s\n' "${rel}"; exit 0; fi
[[ ! -e ${root}/${newrel} ]] || fail "Already exists: ${newrel}"
for suffix in .org .org_archive; do
  if [[ -e ${root}/${rel}/${new}${suffix} ]]; then fail "Already exists: ${rel}/${new}${suffix}"; fi
done
mv "${root}/${rel}" "${root}/${newrel}"
for suffix in .org .org_archive; do
  if [[ -e ${root}/${newrel}/${oldname}${suffix} ]]; then
    mv "${root}/${newrel}/${oldname}${suffix}" "${root}/${newrel}/${new}${suffix}"
  fi
done
printf '%s\n' "${newrel}"
