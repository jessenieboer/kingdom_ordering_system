#!/usr/bin/env bash
# Install Emacs and org-ql on the Grok Bot computer, which Query needs.
# Usage: install-org-ql.sh
# Does nothing when org-ql already loads. Otherwise installs emacs-nox with apt when Emacs
# is missing, installs org-ql from MELPA into ~/.local/share/kingdom-emacs/elpa (or $KOS_ELPA),
# and checks the load again. Needs sudo for the Emacs install.
# Recompiles any byte-compiled .elc older than its .el source.
# Requires: bash 4.4+.
# Exit codes: 0 org-ql loads, 1 install failed or org-ql still won't load, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -ne 0 ]]; then
  printf '%s\n' "Usage: install-org-ql.sh" >&2
  exit 2
fi
export KOS_ELPA=${KOS_ELPA:-${HOME}/.local/share/kingdom-emacs/elpa}

load_check() {
  emacs --batch -Q --load "${lib_dir}/elpa-common.el" \
    --eval "(progn (kos-elpa-init) (require 'org-ql))" > /dev/null 2>&1
}

recompile_stale() {
  [[ -d ${KOS_ELPA} ]] || return 0
  emacs --batch -Q --load "${lib_dir}/elpa-common.el" \
    --eval "(progn (kos-elpa-init) (kos-elpa-recompile-stale))" > /dev/null 2>&1 || true
}

if command -v emacs > /dev/null 2>&1 && load_check; then
  recompile_stale
  printf '%s\n' "org-ql loads from ${KOS_ELPA}"
  exit 0
fi

if ! command -v emacs > /dev/null 2>&1; then
  command -v apt-get > /dev/null 2>&1 || fail "Emacs is missing and apt-get is not available"
  sudo apt-get update && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y emacs-nox
  command -v emacs > /dev/null 2>&1 || fail "Emacs install failed"
fi

emacs --batch -Q --load "${lib_dir}/elpa-common.el" \
  --eval "(progn (setq package-user-dir (kos-elpa-dir)) (add-to-list 'package-archives '(\"melpa\" . \"https://melpa.org/packages/\") t) (package-initialize) (package-refresh-contents) (package-install 'org-ql))"

recompile_stale
if load_check; then
  printf '%s\n' "org-ql loads from ${KOS_ELPA}"
else
  fail "org-ql still won't load from ${KOS_ELPA}"
fi
