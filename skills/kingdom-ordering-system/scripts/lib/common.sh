# shellcheck shell=bash
# Shared bash helpers for the kingdom-ordering-system scripts.
# Not executable; source it, do not run it.
prog=$(basename "$0" .sh)
# shellcheck disable=SC2034 # read by sourcing scripts
lib_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck disable=SC2034 # read by sourcing scripts
scripts_dir=$(dirname "${lib_dir}")

fail() { printf '%s\n' "${prog}: $1" >&2; exit "${2:-1}"; }
fail_usage() { fail "$1" 2; }
require_emacs() { command -v emacs > /dev/null 2>&1 || fail "emacs is not installed"; }
require_file() { [[ -f $1 ]] || fail "No such file: $1"; }
require_readable_file() { require_file "$1"; [[ -r $1 ]] || fail "Cannot read: $1"; }

# read_titles MODE ARGS...: collect heading titles into the titles_text variable, newline-separated.
# MODE positional: ARGS are the titles (at least one).
# MODE stdin: read one title per line from stdin; blank lines are skipped.
# MODE auto: ARGS are the titles, unless ARGS is exactly "--titles-stdin", which selects stdin mode.
# A trailing CR (CRLF input) is stripped. An empty title, or no titles at all, is a usage error (exit 2).
read_titles() {
  local mode=$1 line title
  shift
  if [[ ${mode} == auto ]]; then
    if [[ $# -eq 1 && $1 == "--titles-stdin" ]]; then mode=stdin; shift; else mode=positional; fi
  fi
  titles_text=
  if [[ ${mode} == stdin ]]; then
    [[ $# -eq 0 ]] || fail_usage "--titles-stdin takes no titles"
    while IFS= read -r line || [[ -n ${line} ]]; do
      line=${line%$'\r'}
      [[ -n ${line} ]] || continue
      titles_text+="${line}"$'\n'
    done
    [[ -n ${titles_text} ]] || fail_usage "--titles-stdin: no titles on stdin"
  else
    [[ $# -ge 1 ]] || fail_usage "No title given"
    for title in "$@"; do
      [[ ${title} != "--titles-stdin" ]] || fail_usage "--titles-stdin must be the only title argument"
      [[ -n ${title} ]] || fail_usage "Empty title"
      titles_text+="${title}"$'\n'
    done
  fi
}

# collect_org_files DIR: set org_files to the *.org files under DIR, recursively and sorted,
# skipping hidden files, *_archive files, and anything under an inbox/ directory.
collect_org_files() {
  local f
  org_files=()
  while IFS= read -r -d '' f; do
    org_files+=("${f}")
  done < <(find "$1" -type f -name '*.org' ! -name '.*' ! -name '*_archive' ! -path '*/inbox/*' -print0 | sort -z)
}

# org_file_has_heading FILE: return 0 when FILE has an org heading, 1 when it has none.
# An unreadable FILE is an error (exit 1), not "no headings".
org_file_has_heading() {
  local rc=0
  [[ -r $1 ]] || fail "Cannot read: $1"
  grep -qE '^\*+ ' -- "$1" || rc=$?
  [[ ${rc} -le 1 ]] || fail "Cannot read: $1"
  return "${rc}"
}

# find_kos_root PATH: set kos_root_found to the nearest ancestor directory of PATH (PATH itself
# when it is a directory) that contains an inbox/ directory, or to the empty string when none.
find_kos_root() {
  local d
  if [[ -d $1 ]]; then d=$1; else d=$(dirname -- "$1"); fi
  d=$(cd "${d}" 2>/dev/null && pwd -P) || d=
  kos_root_found=
  while [[ -n ${d} ]]; do
    # shellcheck disable=SC2034 # kos_root_found is read by sourcing scripts
    if [[ -d ${d}/inbox ]]; then kos_root_found=${d}; return 0; fi
    [[ ${d} != / ]] || break
    d=$(dirname -- "${d}")
  done
  return 0
}
