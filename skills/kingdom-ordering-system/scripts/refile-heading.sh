#!/usr/bin/env bash
# Refile one org heading's subtree by exact title (no stars, todo state, or tags).
# Usage: refile-heading.sh FILE TITLE TARGET-FILE [TARGET-HEADING]
# With TARGET-HEADING the subtree becomes its last child; without, it goes to the end of TARGET-FILE at top level.
# Stars are re-leveled to fit. TARGET-FILE is created when missing. Both files are saved.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -lt 3 || $# -gt 4 ]]; then
  printf '%s\n' "Usage: refile-heading.sh FILE TITLE TARGET-FILE [TARGET-HEADING]" >&2
  exit 2
fi
file=$1 title=$2 target_file=$3 target_heading=${4:-}
require_emacs
require_file "${file}"
export KOS_REFILE_FILE=${file} KOS_REFILE_TITLE=${title}
export KOS_REFILE_TARGET_FILE=${target_file} KOS_REFILE_TARGET_HEADING=${target_heading}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let* ((src (find-file-noselect (getenv "KOS_REFILE_FILE")))
             (dst (find-file-noselect (expand-file-name (getenv "KOS_REFILE_TARGET_FILE"))))
             (title (getenv "KOS_REFILE_TITLE"))
             (thead (getenv "KOS_REFILE_TARGET_HEADING")))
        (dolist (b (list src dst))
          (with-current-buffer b (unless (derived-mode-p (quote org-mode)) (org-mode))))
        (kos-refile-subtree src (with-current-buffer src (kos-find-heading title)) dst thead)
        (save-some-buffers t))
    (error (message "refile-heading: %s" (error-message-string err)) (kill-emacs 1))))'
