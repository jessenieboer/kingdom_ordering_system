#!/usr/bin/env bash
# Append one domain's archive file to another domain's archive file (map-domains Merge).
# Usage: append-archive.sh KOS-ROOT FROM-DOMAIN TO-DOMAIN
# Appends FROM-DOMAIN's <name>.org_archive to TO-DOMAIN's <name>.org_archive, creating it if missing.
# FROM-DOMAIN's archive file is left as it is. A missing or empty source archive does nothing.
# Prints the destination archive file when something was appended.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing domain, 2 bad usage or bad path.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: append-archive.sh KOS-ROOT FROM-DOMAIN TO-DOMAIN" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

kos_root "$1"
kos_rel "$2"
from=${rel}
kos_rel "$3"
to=${rel}
domain_exists "${from}"
domain_exists "${to}"
[[ ${from} != "${to}" ]] || fail "FROM-DOMAIN and TO-DOMAIN are the same domain"
src=${root}/${from}/$(basename "${from}").org_archive
dst=${root}/${to}/$(basename "${to}").org_archive
if [[ -s ${src} ]]; then
  if [[ -s ${dst} && -n $(tail -c1 "${dst}") ]]; then printf '\n' >> "${dst}"; fi
  cat "${src}" >> "${dst}"
  printf '%s\n' "${to}/$(basename "${to}").org_archive"
fi
