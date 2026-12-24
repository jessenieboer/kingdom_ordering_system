#!/usr/bin/env bash
# Create a kos-root: the folder, its inbox/, an empty charter.txt, and inbox/captures.org.
# Usage: create-kos-root.sh KOS-ROOT
# KOS-ROOT is the kos-root path, e.g. /workspace/<kos-root>. Existing files are left as they are.
# Requires: bash 4.4+.
# Exit codes: 0 success, 1 cannot create, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

[[ $# -eq 1 ]] || fail_usage "Usage: create-kos-root.sh KOS-ROOT"
root=${1%/}
[[ -n ${root} ]] || fail_usage "Usage: create-kos-root.sh KOS-ROOT"
[[ ! -e ${root} || -d ${root} ]] || fail "Not a directory: ${root}"
mkdir -p "${root}/inbox"
[[ -e ${root}/charter.txt ]] || : > "${root}/charter.txt"
[[ -e ${root}/inbox/captures.org ]] || printf '%s\n' "#+ARCHIVE: %s_archive::" > "${root}/inbox/captures.org"
printf '%s\n' "kos-root ready: ${root}"
