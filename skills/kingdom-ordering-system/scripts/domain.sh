#!/usr/bin/env bash
# Manage kingdom and region folders under a kos-root (map-domains).
# Usage: domain.sh show KOS-ROOT
#        domain.sh create KOS-ROOT DOMAIN
#        domain.sh move KOS-ROOT DOMAIN NEW-PARENT
#        domain.sh rename KOS-ROOT DOMAIN NEW-NAME
#        domain.sh retire KOS-ROOT DOMAIN
#        domain.sh append-archive KOS-ROOT FROM-DOMAIN TO-DOMAIN
#        domain.sh merge-workers SRC-WORKERS DST-WORKERS
# Subcommands:
#   show            print kingdom/region folders nested, skipping inbox/ and hidden/*-retired folders.
#   create          create DOMAIN under an existing parent with charter.txt, <name>.org, and
#                   (for a kingdom) WORKERS.md where missing. Prints DOMAIN.
#   move            move DOMAIN under NEW-PARENT ("." for the kos-root itself), merging/removing
#                   WORKERS.md when a kingdom becomes a region or adding it when promoted. Prints new path.
#   rename          rename DOMAIN folder and its <name>.org/.org_archive to NEW-NAME. Prints new path.
#   retire          move DOMAIN into "<kos-root>-retired" (suffixing .2, .3 on collision). Prints dest.
#   append-archive  append FROM-DOMAIN's .org_archive to TO-DOMAIN's (source unchanged). Prints dest.
#   merge-workers   append SRC-WORKERS "## " entries missing from DST-WORKERS (creates DST if missing).
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 missing domain/kos-root or name conflict, 2 bad usage or bad path.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

usage() {
  printf '%s\n' \
    "Usage: domain.sh show KOS-ROOT" \
    "       domain.sh create KOS-ROOT DOMAIN" \
    "       domain.sh move KOS-ROOT DOMAIN NEW-PARENT" \
    "       domain.sh rename KOS-ROOT DOMAIN NEW-NAME" \
    "       domain.sh retire KOS-ROOT DOMAIN" \
    "       domain.sh append-archive KOS-ROOT FROM-DOMAIN TO-DOMAIN" \
    "       domain.sh merge-workers SRC-WORKERS DST-WORKERS" >&2
  exit 2
}

[[ $# -ge 1 ]] || usage
sub=$1
shift

case "${sub}" in
  show)
    [[ $# -eq 1 ]] || usage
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
    ;;

  create)
    [[ $# -eq 2 ]] || usage
    kos_root "$1"
    kos_rel "$2"
    parent=$(dirname "${rel}")
    [[ -d ${root}/${parent} ]] || fail "No such parent domain: ${parent}"
    [[ ! -e ${root}/${rel} || -d ${root}/${rel} ]] || fail "Not a directory: ${rel}"
    mkdir -p "${root}/${rel}"
    add_domain_files "${rel}"
    printf '%s\n' "${rel}"
    ;;

  move)
    [[ $# -eq 3 ]] || usage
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
    ;;

  rename)
    [[ $# -eq 3 ]] || usage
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
    ;;

  retire)
    [[ $# -eq 2 ]] || usage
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
    ;;

  append-archive)
    [[ $# -eq 3 ]] || usage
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
    ;;

  merge-workers)
    [[ $# -eq 2 ]] || usage
    [[ ! -e $1 || -f $1 ]] || fail "Not a file: $1"
    [[ ! -e $2 || -f $2 ]] || fail "Not a file: $2"
    [[ $(readlink -f "$1") != $(readlink -f "$2") ]] || fail "Source and destination are the same file"
    merge_workers "$1" "$2"
    ;;

  *) usage ;;
esac
