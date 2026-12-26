#!/usr/bin/env bash
# Run a command against a disposable copy of a kos-root.
# Usage: with-kos-sandbox.sh [--kos-root DIR] -- COMMAND [ARGS ...]
# Copies DIR (default /workspace/jessenieboer) into a fresh /tmp/kos-sandbox-XXXXXX,
# exports KOS_SANDBOX pointing at the copy, runs COMMAND with ARGS, then removes
# the sandbox on exit (including signals). Exits with COMMAND's exit code.
# Exit codes: COMMAND's status; 2 usage or path error; 127 COMMAND not found.
set -Eeuo pipefail

usage() {
  printf '%s\n' "Usage: with-kos-sandbox.sh [--kos-root DIR] -- COMMAND [ARGS ...]" >&2
}

kos_root=/workspace/jessenieboer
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
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      break
      ;;
    *)
      printf 'with-kos-sandbox.sh: expected -- before COMMAND (got %s)\n' "$1" >&2
      usage
      exit 2
      ;;
  esac
done

if [[ $# -eq 0 ]]; then
  usage
  exit 2
fi
if [[ ! -d $kos_root ]]; then
  printf 'with-kos-sandbox.sh: kos-root not found: %s\n' "$kos_root" >&2
  exit 2
fi

sandbox=$(mktemp -d /tmp/kos-sandbox-XXXXXX)
# cleanup runs from the EXIT trap.
# shellcheck disable=SC2329
cleanup() {
  local rc=$?
  case $sandbox in
    /tmp/kos-sandbox-*) rm -rf -- "$sandbox" || true ;;
  esac
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

cp -a -- "$kos_root"/. "$sandbox"/
export KOS_SANDBOX=$sandbox

rc=0
"$@" || rc=$?
exit "$rc"
