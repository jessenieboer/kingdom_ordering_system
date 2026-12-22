#!/usr/bin/env bash
# Create one domain folder with its new-domain files (map-domains Create).
# Usage: create-domain.sh KOS-ROOT DOMAIN
# DOMAIN is the new domain's path relative to the kos-root, e.g. Household or Household/Jesse.
# Its parent must already exist. Missing parent folders are an error, so a typo doesn't create stray domains.
# Adds, only where missing: an empty charter.txt, and <domain name>.org with
# "#+ARCHIVE: %s_archive::" as its first line and "#+STARTUP: logdone" as its second;
# in a kingdom folder also an empty WORKERS.md. An existing folder only gets missing files.
# Prints the domain path.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing kos-root or parent, 2 bad usage or bad domain path.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: create-domain.sh KOS-ROOT DOMAIN" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

kos_root "$1"
kos_rel "$2"
parent=$(dirname "${rel}")
[[ -d ${root}/${parent} ]] || fail "No such parent domain: ${parent}"
[[ ! -e ${root}/${rel} || -d ${root}/${rel} ]] || fail "Not a directory: ${rel}"
mkdir -p "${root}/${rel}"
add_domain_files "${rel}"
printf '%s\n' "${rel}"
