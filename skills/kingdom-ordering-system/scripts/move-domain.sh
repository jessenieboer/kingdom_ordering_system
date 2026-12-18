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
  local saved=${rel:-}
  kos_rel "${d}"
  prel=${rel}
  rel=${saved}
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
