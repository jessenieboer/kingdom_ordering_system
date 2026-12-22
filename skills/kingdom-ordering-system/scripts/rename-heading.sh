#!/usr/bin/env bash
# Rename one org heading by exact title (no stars, todo state, or tags).
# Usage: rename-heading.sh FILE TITLE NEW-TITLE
# Replaces the heading's title in place with NEW-TITLE, keeping its level, todo state, priority
# cookie, tags, COMMENT keyword, planning line, :PROPERTIES:, body, and children unchanged.
# NEW-TITLE is the new heading text without stars, todo state, or tags; it cannot be empty or span more than one line.
# Renaming to the current title changes nothing. A NEW-TITLE that another heading already has is an error,
# because the other scripts find headings by title and fail on duplicates.
# A :PROPERTIES: drawer separated from its heading (or planning line) by blank lines, or split in two,
# is re-attached directly below the heading or its SCHEDULED:/DEADLINE:/CLOSED: line.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: rename-heading.sh FILE TITLE NEW-TITLE" >&2
  exit 2
fi
file=$1
title=$2
value=$3
if [[ ! -f ${file} ]]; then
  printf '%s\n' "rename-heading: No such file: ${file}" >&2
  exit 1
fi
export KOS_SET_FILE=${file}
export KOS_SET_TITLE=${title}
export KOS_SET_VALUE=${value}

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (defun kos-heading-count (title)
    (let ((n 0))
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward org-heading-regexp nil t)
          (when (string-equal (org-get-heading t t t t) title)
            (setq n (1+ n)))))
      n))
  (condition-case err
      (let ((file (getenv "KOS_SET_FILE"))
            (title (getenv "KOS_SET_TITLE"))
            (value (getenv "KOS_SET_VALUE"))
            (inhibit-message t))
        (when (or (string-empty-p (string-trim value)) (string-match-p "\n" value))
          (error "NEW-TITLE must be a non-empty single line: %s" value))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (kos-reattach-properties)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (unless (string-equal value title)
          (when (> (kos-heading-count value) 0)
            (error "A heading titled %s already exists in %s" value (buffer-name)))
          (let ((commented (org-element-property :commentedp (org-element-at-point))))
            (org-edit-headline value)
            (when commented
              (org-back-to-heading t)
              (looking-at org-complex-heading-regexp)
              (goto-char (or (match-beginning 4) (match-end 0)))
              (unless (match-beginning 4) (insert " "))
              (insert org-comment-string " ")))
          (unless (string-equal (org-get-heading t t t t) value)
            (error "NEW-TITLE cannot be stored as a heading title: %s" value)))
        (save-buffer))
    (error (message "rename-heading: %s" (error-message-string err)) (kill-emacs 1))))'
