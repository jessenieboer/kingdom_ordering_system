#!/usr/bin/env bash
# Install and start the background git sync that keeps the kos-root matched to its git remote.
# Usage: install-kos-sync.sh KOS-ROOT
# Installs kos-sync.sh as ~/.local/bin/kos-sync: from this folder's kos-sync.sh when this
# script runs inside a checkout, otherwise downloaded from
# https://raw.githubusercontent.com/jessenieboer/kingdom_ordering_system/jn/skills/kingdom-ordering-system/scripts/kos-sync.sh
# Then restarts the sync on KOS-ROOT (kos-sync stop; kos-sync ensure KOS-ROOT) and checks that
# kos-sync status prints running.
# Every 60 seconds the sync commits kos-root changes as "kos: sync", rebases onto origin, and
# pushes. It idles until the kos-root is a git repo with an origin remote.
# Requires: bash 4.4+, curl when not run from a checkout.
# Exit codes: 0 running, 1 install or start failed, 2 bad usage or missing kos-root.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: install-kos-sync.sh KOS-ROOT" >&2
  exit 2
fi
root=$1
if [[ ! -d ${root} ]]; then
  printf '%s\n' "install-kos-sync: No such kos-root directory: ${root}" >&2
  exit 2
fi
root=$(cd "${root}" && pwd)
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
url=https://raw.githubusercontent.com/jessenieboer/kingdom_ordering_system/jn/skills/kingdom-ordering-system/scripts/kos-sync.sh
dest=${HOME}/.local/bin/kos-sync
tmp=$(mktemp)
trap 'rm -f "${tmp}"' EXIT

if [[ -f ${here}/kos-sync.sh ]]; then
  cp "${here}/kos-sync.sh" "${tmp}"
else
  if ! curl -fsSL "${url}" -o "${tmp}"; then
    printf '%s\n' "install-kos-sync: cannot download ${url}" >&2
    exit 1
  fi
fi
if ! bash -n "${tmp}"; then
  printf '%s\n' "install-kos-sync: kos-sync.sh is not valid bash" >&2
  exit 1
fi
install -D -m 755 "${tmp}" "${dest}"

export PATH="${HOME}/.local/bin:${PATH}"
"${dest}" stop > /dev/null || true
"${dest}" ensure "${root}"
status=$("${dest}" status || true)
printf '%s\n' "${status}"
if grep -q running <<< "${status}"; then
  exit 0
fi
printf '%s\n' "install-kos-sync: kos-sync is not running" >&2
exit 1
