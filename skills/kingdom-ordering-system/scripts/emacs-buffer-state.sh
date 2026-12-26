#!/usr/bin/env bash
# Report whether files are open in Emacs and whether their buffers are safe to replace.
# Usage: emacs-buffer-state.sh [--socket SOCKET|-s SOCKET] FILE [FILE ...]
# Queries a running Emacs server with emacsclient (SOCKET names the server socket).
# Prints one line per file: <state><TAB>modtime=<ok|stale|na><TAB><file>
#   not-open     no buffer visits FILE (modtime=na)
#   open-clean   visited, unmodified, and no unsaved auto-save
#   modified     visited and (buffer-modified-p)
#   autosaved    visited, modified, and auto-saved since the last save
#                (recent-auto-save-p, or an auto-save file newer than the buffer's file)
#   modtime=ok     (verify-visited-file-modtime) is true: disk matches what Emacs read
#   modtime=stale  the file changed on disk since Emacs read or saved it
# Exit codes: 0 every file reported, 2 usage error, 3 no Emacs server reachable,
# 4 emacsclient query failed.
set -Eeuo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/emacs-state.sh
source "$here/lib/emacs-state.sh"

usage() {
  printf '%s\n' "Usage: emacs-buffer-state.sh [--socket SOCKET|-s SOCKET] FILE [FILE ...]" >&2
}

socket=
files=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --socket|-s)
      if [[ $# -lt 2 ]]; then usage; exit 2; fi
      socket=$2
      shift 2
      ;;
    --socket=*)
      socket=${1#--socket=}
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      files+=("$@")
      break
      ;;
    -*)
      printf 'emacs-buffer-state.sh: unknown option: %s\n' "$1" >&2
      usage
      exit 2
      ;;
    *)
      files+=("$1")
      shift
      ;;
  esac
done

if [[ ${#files[@]} -eq 0 ]]; then
  usage
  exit 2
fi
if ! command -v emacsclient >/dev/null 2>&1; then
  printf '%s\n' "emacs-buffer-state.sh: emacsclient is not installed; no Emacs server reachable" >&2
  exit 3
fi

if ! emacs_server_alive "$socket"; then
  if [[ -n $socket ]]; then
    printf 'emacs-buffer-state.sh: no Emacs server reachable on socket %s\n' "$socket" >&2
  else
    printf '%s\n' "emacs-buffer-state.sh: no Emacs server reachable" >&2
  fi
  exit 3
fi

rc=0
for f in "${files[@]}"; do
  abs=$(emacs_abs_path "$f")
  if ! line=$(emacs_buffer_state "$socket" "$abs"); then
    printf 'emacs-buffer-state.sh: emacsclient query failed for %s\n' "$f" >&2
    rc=4
    continue
  fi
  state=${line%%$'\t'*}
  mod=${line#*$'\t'}
  printf '%s\tmodtime=%s\t%s\n' "$state" "$mod" "$f"
done
exit "$rc"
