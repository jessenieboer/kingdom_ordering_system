#!/usr/bin/env bash
# Create a kos-root: the folder, its inbox/, an empty charter.txt, and inbox/captures.org.
# Usage: create-kos-root.sh KOS-ROOT
# KOS-ROOT is the kos-root path, e.g. /workspace/<kos-root>. Existing files are left as they are.
# charter.txt and inbox/captures.org are added only if missing; captures.org starts with
# the line "#+ARCHIVE: %s_archive::".
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 cannot create, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: create-kos-root.sh KOS-ROOT" >&2
  exit 2
fi
root=${1%/}
if [[ -z ${root} ]]; then
  printf '%s\n' "Usage: create-kos-root.sh KOS-ROOT" >&2
  exit 2
fi
if [[ -e ${root} && ! -d ${root} ]]; then
  printf '%s\n' "create-kos-root: Not a directory: ${root}" >&2
  exit 1
fi
mkdir -p "${root}/inbox"
if [[ ! -e ${root}/charter.txt ]]; then
  : > "${root}/charter.txt"
fi
if [[ ! -e ${root}/inbox/captures.org ]]; then
  printf '%s\n' "#+ARCHIVE: %s_archive::" > "${root}/inbox/captures.org"
fi
printf '%s\n' "kos-root ready: ${root}"
