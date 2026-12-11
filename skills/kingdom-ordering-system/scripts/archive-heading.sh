#!/usr/bin/env bash
# Archive one org heading by exact title (no stars, todo state, or tags).
# Usage: archive-heading.sh FILE TITLE
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file, 2 bad usage, 255 Emacs error (no or duplicate heading).
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: archive-heading.sh FILE TITLE" >&2
  exit 2
fi
file=$1
title=$2
if [[ ! -f ${file} ]]; then
  printf '%s\n' "No such file: ${file}" >&2
  exit 1
fi
export KOS_ARCHIVE_FILE=${file}
export KOS_ARCHIVE_TITLE=${title}
emacs -Q --batch --eval '(progn
  (require (quote org))
  (let ((file (getenv "KOS_ARCHIVE_FILE"))
        (title (getenv "KOS_ARCHIVE_TITLE")))
    (find-file file)
    (org-mode)
    (goto-char (point-min))
    (let (found)
      (while (re-search-forward org-heading-regexp nil t)
        (when (string-equal (org-get-heading t t t t) title)
          (when found (error "Multiple headings titled %s" title))
          (setq found (point))))
      (unless found (error "No heading titled %s" title))
      (goto-char found)
      (org-back-to-heading t)
      (org-archive-subtree)
      (save-some-buffers t))))'
