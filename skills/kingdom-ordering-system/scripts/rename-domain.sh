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

prog=$(basename "$0" .sh)

fail() { printf '%s\n' "${prog}: $1" >&2; exit "${2:-1}"; }

# kos_root ARG: set root to the absolute kos-root path without trailing slash.
kos_root() {
  local r=${1%/}
  [[ -n ${r} ]] || r=/
  [[ -d ${r} ]] || fail "No such kos-root directory: $1"
  root=$(cd "${r}" && pwd -P)
}

# kos_rel ARG: set rel to the domain path relative to the kos-root, normalized.
kos_rel() {
  local d=$1
  while [[ ${d} == ./* ]]; do d=${d#./}; done
  while [[ ${d} == */ ]]; do d=${d%/}; done
  [[ -n ${d} && ${d} != . ]] || fail "Empty domain path" 2
  [[ ${d} != /* ]] || fail "Domain path must be relative to the kos-root: $1" 2
  [[ /${d}/ != */../* && /${d}/ != */./* && ${d} != *//* ]] || fail "Bad domain path: $1" 2
  [[ ${d} != inbox && ${d} != inbox/* ]] || fail "inbox is not a domain" 2
  rel=${d}
}

# kos_parent ARG: set prel to the parent domain path, or . for the kos-root itself.
kos_parent() {
  local d=$1
  while [[ ${d} == ./* ]]; do d=${d#./}; done
  while [[ ${d} == */ ]]; do d=${d%/}; done
  if [[ -z ${d} || ${d} == . ]]; then prel=.; return; fi
  kos_rel "${d}"
  prel=${rel}
}

domain_exists() { [[ -d ${root}/$1 ]] || fail "No such domain: $1"; }

is_kingdom() { [[ $1 != */* ]]; }

kingdom_of() { printf '%s\n' "${1%%/*}"; }

# add_domain_files REL: add charter.txt, <name>.org, and for a kingdom WORKERS.md, where missing.
add_domain_files() {
  local d=${root}/$1 name
  name=$(basename "$1")
  [[ -e ${d}/charter.txt ]] || : > "${d}/charter.txt"
  if [[ ! -e ${d}/${name}.org ]]; then
    printf '%s\n' "#+ARCHIVE: %s_archive::" "#+STARTUP: logdone" > "${d}/${name}.org"
  fi
  if is_kingdom "$1" && [[ ! -e ${d}/WORKERS.md ]]; then
    : > "${d}/WORKERS.md"
  fi
}

# merge_workers SRC DST: append each "## " entry of SRC whose heading DST lacks. Creates DST if missing.
merge_workers() {
  local src=$1 dst=$2 tmp line heading keep=0 in=0
  local -a buf=()
  local -A have=()
  [[ -f ${src} ]] || return 0
  [[ -e ${dst} ]] || : > "${dst}"
  while IFS= read -r line || [[ -n ${line} ]]; do
    if [[ ${line} == "## "* ]]; then
      heading=${line%"${line##*[![:space:]]}"}
      have[${heading}]=1
    fi
  done < "${dst}"
  tmp=$(mktemp)
  cp "${dst}" "${tmp}"
  emit_entry() {
    if [[ ${in} -eq 1 && ${keep} -eq 1 ]]; then
      if [[ -s ${tmp} && -n $(tail -c1 "${tmp}") ]]; then printf '\n' >> "${tmp}"; fi
      if [[ -s ${tmp} ]]; then printf '\n' >> "${tmp}"; fi
      printf '%s\n' "${buf[@]}" >> "${tmp}"
    fi
  }
  while IFS= read -r line || [[ -n ${line} ]]; do
    if [[ ${line} == "## "* ]]; then
      emit_entry
      buf=()
      in=1
      heading=${line%"${line##*[![:space:]]}"}
      if [[ -n ${have[${heading}]:-} ]]; then keep=0; else keep=1; have[${heading}]=1; fi
    fi
    if [[ ${in} -eq 1 ]]; then buf+=("${line}"); fi
  done < "${src}"
  emit_entry
  mv "${tmp}" "${dst}"
}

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
