#!/usr/bin/env bash
# Add or remove one tag on one org heading by exact title (no stars, todo state, or tags).
# Usage: set-tag.sh FILE TITLE TAG        add TAG
#        set-tag.sh FILE TITLE --remove TAG  remove TAG
# TAG may start with @ (context) or # (worker), with or without the colons.
# Adding a present tag, or removing an absent one, changes nothing.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -lt 3 || $# -gt 4 || ( $# -eq 4 && $3 != "--remove" ) || ( $# -eq 3 && $3 == "--remove" ) ]]; then
  printf '%s\n' "Usage: set-tag.sh FILE TITLE [--remove] TAG" >&2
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
if [[ $# -eq 4 ]]; then export KOS_SET_TAG=$4; fi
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
        (let* ((remove (string-equal value "--remove"))
               (tag (string-trim (if remove (or (getenv "KOS_SET_TAG") "") value) ":+" ":+")))
          (when (or (string-empty-p tag) (not (string-match-p (rx bos (one-or-more (any alnum "_@#%")) eos) tag)))
            (error "Invalid tag: %s" tag))
          (org-toggle-tag tag (if remove (quote off) (quote on))))
        (save-buffer))
    (error (message "set-tag: %s" (error-message-string err)) (kill-emacs 1))))'
