#!/usr/bin/env bash
# Set or clear the priority cookie of one org heading by exact title (no stars, todo state, or tags).
# Usage: set-priority.sh FILE TITLE PRIORITY
# PRIORITY is A, B, or C (with or without the [# ]), or none to clear the cookie.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: set-priority.sh FILE TITLE PRIORITY" >&2
  exit 2
fi
file=$1
title=$2
value=$3
if [[ ! -f ${file} ]]; then
  printf '%s\n' "No such file: ${file}" >&2
  exit 1
fi
export KOS_SET_FILE=${file}
export KOS_SET_TITLE=${title}
export KOS_SET_VALUE=${value}

emacs -Q --batch --eval '(progn
  (require (quote org))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (defun kos-find-heading (title)
    (let (found)
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward org-heading-regexp nil t)
          (when (string-equal (org-get-heading t t t t) title)
            (when found (error "Multiple headings titled %s in %s" title (buffer-name)))
            (setq found (line-beginning-position)))))
      (unless found (error "No heading titled %s in %s" title (buffer-name)))
      found))
  (condition-case err
      (let ((file (getenv "KOS_SET_FILE"))
            (title (getenv "KOS_SET_TITLE"))
            (value (getenv "KOS_SET_VALUE"))
            (inhibit-message t))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (let ((p (upcase (if (and (> (length value) 3) (string-prefix-p "[#" value) (string-suffix-p "]" value)) (substring value 2 -1) value))))
          (cond
           ((string-equal p "NONE") (org-priority (quote remove)))
           ((member p (quote ("A" "B" "C"))) (org-priority (string-to-char p)))
           (t (error "Priority must be A, B, C, or none: %s" value))))
        (save-buffer))
    (error (message "set-priority: %s" (error-message-string err)) (kill-emacs 1))))'
