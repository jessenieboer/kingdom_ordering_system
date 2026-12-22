#!/usr/bin/env bash
# Move one domain folder under a new parent (map-domains Move).
# Usage: move-domain.sh KOS-ROOT DOMAIN NEW-PARENT
# NEW-PARENT is a domain path relative to the kos-root, or . for the kos-root itself.
# Moves the folder under NEW-PARENT, keeping its name. Fails if that parent already has that name,
# or if NEW-PARENT is the domain itself or inside it.
# A kingdom that becomes a region: its WORKERS.md is merged into its new parent kingdom's WORKERS.md
# (entries whose "## " heading is already there are skipped), then removed.
# A region that becomes a kingdom: an empty WORKERS.md is added if missing.
# Prints the domain's new path.
# Domain paths are relative to the kos-root; "." is the kos-root itself where a parent is taken.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing domain or parent, or name taken, 2 bad usage or bad path.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: move-domain.sh KOS-ROOT DOMAIN NEW-PARENT" >&2
  exit 2
fi

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

kos_root "$1"
kos_rel "$2"
kos_parent "$3"
domain_exists "${rel}"
if [[ ${prel} != . ]]; then domain_exists "${prel}"; fi
name=$(basename "${rel}")
oldparent=$(dirname "${rel}")
if [[ ${prel} == "${oldparent}" ]]; then printf '%s\n' "${rel}"; exit 0; fi
if [[ ${prel} == "${rel}" || ${prel} == "${rel}/"* ]]; then fail "Cannot move ${rel} inside itself"; fi
if [[ ${prel} == . ]]; then newrel=${name}; else newrel=${prel}/${name}; fi
[[ ! -e ${root}/${newrel} ]] || fail "Already exists: ${newrel}"
was_kingdom=0
if is_kingdom "${rel}"; then was_kingdom=1; fi
mv "${root}/${rel}" "${root}/${newrel}"
if [[ ${was_kingdom} -eq 1 ]] && ! is_kingdom "${newrel}"; then
  k=$(kingdom_of "${newrel}")
  if [[ -f ${root}/${newrel}/WORKERS.md ]]; then
    merge_workers "${root}/${newrel}/WORKERS.md" "${root}/${k}/WORKERS.md"
    rm "${root}/${newrel}/WORKERS.md"
  fi
elif [[ ${was_kingdom} -eq 0 ]] && is_kingdom "${newrel}"; then
  [[ -e ${root}/${newrel}/WORKERS.md ]] || : > "${root}/${newrel}/WORKERS.md"
fi
printf '%s\n' "${newrel}"
