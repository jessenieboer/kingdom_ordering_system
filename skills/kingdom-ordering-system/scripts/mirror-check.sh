#!/usr/bin/env bash
# Compare staged files with their repo targets by SHA-256 and executable bit.
# Usage: mirror-check.sh STAGING-DIR REPO-DIR [REL-PATH ...]
#        mirror-check.sh STAGING-DIR REPO-DIR --pairs-stdin
# Each REL-PATH names the same relative path under both directories.
# --pairs-stdin reads one pair per line: SRC<TAB>DST (paths relative to
# STAGING-DIR and REPO-DIR, or absolute), or a single REL-PATH. Blank lines and
# lines starting with # are skipped. With no paths and no --pairs-stdin, every
# regular file under STAGING-DIR is compared at the same relative path.
# Prints one line per pair: <status><TAB><path>
#   identical            same content and same executable bit
#   differs<TAB><path><TAB>content|mode|content,mode
#   missing<TAB><path><TAB>staging|repo|staging,repo
# <path> is the repo-side path as given (relative paths stay relative).
# Exit codes: 0 all identical, 1 any differs or missing, 2 usage or path error.
set -Eeuo pipefail

usage() {
  printf '%s\n' "Usage: mirror-check.sh STAGING-DIR REPO-DIR [REL-PATH ...]" \
    "       mirror-check.sh STAGING-DIR REPO-DIR --pairs-stdin" >&2
}

if [[ $# -ge 1 && ( $1 == -h || $1 == --help ) ]]; then
  usage
  exit 0
fi
if [[ $# -lt 2 ]]; then
  usage
  exit 2
fi

staging=$1
repo=$2
shift 2

if [[ ! -d $staging ]]; then
  printf 'mirror-check.sh: no such staging directory: %s\n' "$staging" >&2
  exit 2
fi
if [[ ! -d $repo ]]; then
  printf 'mirror-check.sh: no such repo directory: %s\n' "$repo" >&2
  exit 2
fi
staging=$(cd "$staging" && pwd -P)
repo=$(cd "$repo" && pwd -P)

pairs_stdin=0
rels=()
for arg in "$@"; do
  if [[ $arg == --pairs-stdin ]]; then
    pairs_stdin=1
  elif [[ $arg == -* ]]; then
    printf 'mirror-check.sh: unknown option: %s\n' "$arg" >&2
    usage
    exit 2
  else
    rels+=("$arg")
  fi
done
if [[ $pairs_stdin -eq 1 && ${#rels[@]} -gt 0 ]]; then
  printf '%s\n' "mirror-check.sh: --pairs-stdin cannot be combined with REL-PATH arguments" >&2
  exit 2
fi

srcs=()
dsts=()
labels=()

add_pair() {
  local src=$1 dst=$2 label=$3
  if [[ $src != /* ]]; then src=$staging/$src; fi
  if [[ $dst != /* ]]; then dst=$repo/$dst; fi
  srcs+=("$src")
  dsts+=("$dst")
  labels+=("$label")
}

if [[ $pairs_stdin -eq 1 ]]; then
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    [[ -z ${line//[[:space:]]/} ]] && continue
    [[ $line == \#* ]] && continue
    if [[ $line == *$'\t'* ]]; then
      src=${line%%$'\t'*}
      dst=${line#*$'\t'}
      dst=${dst%%$'\t'*}
      if [[ -z $src || -z $dst ]]; then
        printf 'mirror-check.sh: bad pair line: %s\n' "$line" >&2
        exit 2
      fi
      add_pair "$src" "$dst" "$dst"
    else
      add_pair "$line" "$line" "$line"
    fi
  done
elif [[ ${#rels[@]} -gt 0 ]]; then
  for rel in "${rels[@]}"; do
    add_pair "$rel" "$rel" "$rel"
  done
else
  while IFS= read -r -d '' f; do
    rel=${f#"$staging"/}
    add_pair "$rel" "$rel" "$rel"
  done < <(find "$staging" -type f -print0 | sort -z)
fi

if [[ ${#srcs[@]} -eq 0 ]]; then
  printf '%s\n' "mirror-check.sh: no files to compare" >&2
  exit 2
fi

exec_bit() {
  if [[ -x $1 ]]; then printf 'x'; else printf '-'; fi
}

bad=0
for i in "${!srcs[@]}"; do
  src=${srcs[$i]}
  dst=${dsts[$i]}
  label=${labels[$i]}
  src_ok=0
  dst_ok=0
  [[ -f $src ]] && src_ok=1
  [[ -f $dst ]] && dst_ok=1
  if [[ $src_ok -eq 0 || $dst_ok -eq 0 ]]; then
    where=
    [[ $src_ok -eq 0 ]] && where=staging
    if [[ $dst_ok -eq 0 ]]; then
      if [[ -n $where ]]; then where=$where,repo; else where=repo; fi
    fi
    printf 'missing\t%s\t%s\n' "$label" "$where"
    bad=1
    continue
  fi
  diffs=()
  if [[ $(sha256sum <"$src" | cut -d' ' -f1) != $(sha256sum <"$dst" | cut -d' ' -f1) ]]; then
    diffs+=(content)
  fi
  if [[ $(exec_bit "$src") != $(exec_bit "$dst") ]]; then
    diffs+=(mode)
  fi
  if [[ ${#diffs[@]} -eq 0 ]]; then
    printf 'identical\t%s\n' "$label"
  else
    joined=$(IFS=,; printf '%s' "${diffs[*]}")
    printf 'differs\t%s\t%s\n' "$label" "$joined"
    bad=1
  fi
done

exit "$bad"
