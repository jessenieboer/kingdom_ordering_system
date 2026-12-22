#!/usr/bin/env bash
# Archive one org heading by exact title (no stars, todo state, or tags).
# Usage: archive-heading.sh FILE TITLE
# Moves the heading's subtree to FILE's archive file, as org-archive-subtree does, and saves both files.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: archive-heading.sh FILE TITLE" >&2
  exit 2
fi
file=$1
title=$2
if [[ ! -f ${file} ]]; then
  printf '%s\n' "archive-heading: No such file: ${file}" >&2
  exit 1
fi
export KOS_ARCHIVE_FILE=${file}
export KOS_ARCHIVE_TITLE=${title}
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-archive))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (condition-case err
      (let ((file (getenv "KOS_ARCHIVE_FILE"))
            (title (getenv "KOS_ARCHIVE_TITLE"))
            (inhibit-message t))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (org-archive-subtree)
        (save-some-buffers t))
    (error (message "archive-heading: %s" (error-message-string err)) (kill-emacs 1))))'
