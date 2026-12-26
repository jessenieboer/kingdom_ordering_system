#!/usr/bin/env bash
# Verification gate for KOS scripts: syntax, shellcheck, executable bit, clean kos-root.
# Usage: check-kos-scripts.sh [--kos-root DIR] [--no-git] [SCRIPT-OR-DIR ...]
# Checks every *.sh in this script's directory (kingdom-ordering-system/scripts/),
# plus any SCRIPT arguments. A DIR argument adds every *.sh directly inside DIR
# (non-recursive, so DIR/lib/ helpers are skipped); a DIR named lib adds only its
# executable *.sh files. scripts/lib/*.sh are sourced helpers and are not
# checked for the executable bit; shellcheck -x still follows them.
# Git check: git -C DIR status --porcelain must be empty. DIR defaults to
# /workspace/jessenieboer. Skipped with --no-git, or when DIR is not a git repo.
# Prints one PASS/FAIL/SKIP line per check and a summary.
# Exit codes: 0 all checks pass, 1 any check fails, 2 usage or path error.
set -Eeuo pipefail

usage() {
  printf '%s\n' "Usage: check-kos-scripts.sh [--kos-root DIR] [--no-git] [SCRIPT-OR-DIR ...]" >&2
}

kos_root=/workspace/jessenieboer
do_git=1
extra=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --kos-root)
      if [[ $# -lt 2 ]]; then usage; exit 2; fi
      kos_root=$2
      shift 2
      ;;
    --kos-root=*)
      kos_root=${1#--kos-root=}
      shift
      ;;
    --no-git)
      do_git=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      extra+=("$@")
      break
      ;;
    -*)
      printf 'check-kos-scripts.sh: unknown option: %s\n' "$1" >&2
      usage
      exit 2
      ;;
    *)
      extra+=("$1")
      shift
      ;;
  esac
done

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

scripts=()
shopt -s nullglob
for f in "$script_dir"/*.sh; do
  scripts+=("$f")
done
shopt -u nullglob

add_script() {
  local abs=$1 dup=0 s
  for s in "${scripts[@]}"; do
    if [[ $s == "$abs" ]]; then dup=1; break; fi
  done
  if [[ $dup -eq 0 ]]; then scripts+=("$abs"); fi
}

for f in "${extra[@]}"; do
  if [[ -d $f ]]; then
    dir_abs=$(cd "$f" && pwd -P)
    found=0
    shopt -s nullglob
    for g in "$dir_abs"/*.sh; do
      if [[ $(basename "$dir_abs") == lib && ! -x $g ]]; then continue; fi
      add_script "$g"
      found=1
    done
    shopt -u nullglob
    if [[ $found -eq 0 ]]; then
      printf 'check-kos-scripts.sh: no *.sh scripts in directory: %s\n' "$f" >&2
      exit 2
    fi
    continue
  fi
  if [[ ! -f $f ]]; then
    printf 'check-kos-scripts.sh: no such script or directory: %s\n' "$f" >&2
    exit 2
  fi
  abs=$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")
  add_script "$abs"
done

if [[ ${#scripts[@]} -eq 0 ]]; then
  printf 'check-kos-scripts.sh: no scripts to check in %s\n' "$script_dir" >&2
  exit 2
fi

have_shellcheck=1
if ! command -v shellcheck >/dev/null 2>&1; then
  have_shellcheck=0
fi

fails=0
checks=0

for f in "${scripts[@]}"; do
  name=$f
  if [[ $(dirname "$f") == "$script_dir" ]]; then name=$(basename "$f"); fi

  checks=$((checks + 1))
  if out=$(bash -n "$f" 2>&1); then
    printf 'PASS bash -n      %s\n' "$name"
  else
    printf 'FAIL bash -n      %s\n' "$name"
    printf '%s\n' "$out" | sed 's/^/    /'
    fails=$((fails + 1))
  fi

  checks=$((checks + 1))
  if [[ $have_shellcheck -eq 0 ]]; then
    printf 'FAIL shellcheck   %s (shellcheck not installed)\n' "$name"
    fails=$((fails + 1))
  elif out=$(cd "$(dirname "$f")" && shellcheck -x "$(basename "$f")" 2>&1); then
    printf 'PASS shellcheck   %s\n' "$name"
  else
    printf 'FAIL shellcheck   %s\n' "$name"
    printf '%s\n' "$out" | sed 's/^/    /'
    fails=$((fails + 1))
  fi

  checks=$((checks + 1))
  if [[ -x $f ]]; then
    printf 'PASS executable   %s\n' "$name"
  else
    printf 'FAIL executable   %s\n' "$name"
    fails=$((fails + 1))
  fi
done

if [[ $do_git -eq 0 ]]; then
  printf '%s\n' "SKIP git clean    --no-git"
elif [[ ! -d $kos_root ]]; then
  printf 'check-kos-scripts.sh: kos-root not found: %s\n' "$kos_root" >&2
  exit 2
elif ! git -C "$kos_root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  printf 'SKIP git clean    %s is not a git repo\n' "$kos_root"
else
  checks=$((checks + 1))
  if ! status=$(git -C "$kos_root" status --porcelain 2>&1); then
    printf 'FAIL git clean    %s (git status failed)\n' "$kos_root"
    printf '%s\n' "$status" | sed 's/^/    /'
    fails=$((fails + 1))
  elif [[ -z $status ]]; then
    printf 'PASS git clean    %s\n' "$kos_root"
  else
    printf 'FAIL git clean    %s\n' "$kos_root"
    printf '%s\n' "$status" | sed 's/^/    /'
    fails=$((fails + 1))
  fi
fi

if [[ $fails -eq 0 ]]; then
  printf 'summary: PASS (%d scripts, %d checks)\n' "${#scripts[@]}" "$checks"
  exit 0
fi
printf 'summary: FAIL (%d of %d checks failed, %d scripts)\n' "$fails" "$checks" "${#scripts[@]}"
exit 1
