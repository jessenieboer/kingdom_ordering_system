#!/usr/bin/env bash
# Install Emacs and org-ql on the Grok Bot computer, which Query needs.
# Usage: install-org-ql.sh
# Does nothing when org-ql already loads. Otherwise installs emacs-nox with apt when Emacs
# is missing, installs org-ql from MELPA into ~/.local/share/kingdom-emacs/elpa (or $KOS_ELPA),
# and checks the load again. Needs sudo for the Emacs install.
# Either way, recompiles any byte-compiled .elc in the install that is older than its .el source,
# so query.sh loads without "newer than byte-compiled file" warnings.
# Requires: bash 4.4+.
# Exit codes: 0 org-ql loads, 1 install failed or org-ql still won't load, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 0 ]]; then
  printf '%s\n' "Usage: install-org-ql.sh" >&2
  exit 2
fi
export KOS_ELPA=${KOS_ELPA:-${HOME}/.local/share/kingdom-emacs/elpa}

load_check() {
  emacs --batch -Q --eval "(progn (setq package-user-dir (expand-file-name \"${KOS_ELPA}\")) (package-initialize) (require 'org-ql))" > /dev/null 2>&1
}

# Recompile byte-compiled files in the org-ql install that are older than their sources.
recompile_stale() {
  [[ -d ${KOS_ELPA} ]] || return 0
  emacs --batch -Q --eval "(progn (require (quote bytecomp)) (require (quote package)) (setq package-user-dir (expand-file-name (getenv \"KOS_ELPA\"))) (package-initialize) (setq load-prefer-newer t byte-compile-verbose nil byte-compile-warnings nil) (dolist (elc (directory-files-recursively package-user-dir \"[.]elc$\")) (let ((el (substring elc 0 -1))) (when (and (file-writable-p elc) (file-exists-p el) (file-newer-than-file-p el elc)) (condition-case nil (byte-compile-file el) (error nil))))))" > /dev/null 2>&1 || true
}

if command -v emacs > /dev/null 2>&1 && load_check; then
  recompile_stale
  printf '%s\n' "org-ql loads from ${KOS_ELPA}"
  exit 0
fi

if ! command -v emacs > /dev/null 2>&1; then
  if ! command -v apt-get > /dev/null 2>&1; then
    printf '%s\n' "install-org-ql: Emacs is missing and apt-get is not available" >&2
    exit 1
  fi
  sudo apt-get update && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y emacs-nox
  if ! command -v emacs > /dev/null 2>&1; then
    printf '%s\n' "install-org-ql: Emacs install failed" >&2
    exit 1
  fi
fi

emacs --batch -Q --eval "(progn (setq package-user-dir (expand-file-name \"${KOS_ELPA}\")) (require 'package) (add-to-list 'package-archives '(\"melpa\" . \"https://melpa.org/packages/\") t) (package-initialize) (package-refresh-contents) (package-install 'org-ql))"

recompile_stale
if load_check; then
  printf '%s\n' "org-ql loads from ${KOS_ELPA}"
else
  printf '%s\n' "install-org-ql: org-ql still won't load from ${KOS_ELPA}" >&2
  exit 1
fi
