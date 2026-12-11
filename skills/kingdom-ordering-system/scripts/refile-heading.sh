#!/usr/bin/env bash
# Refile one org heading's subtree by exact title (no stars, todo state, or tags).
# Usage: refile-heading.sh FILE TITLE TARGET-FILE [TARGET-HEADING]
# With TARGET-HEADING the subtree becomes its last child; without, it goes to the end of TARGET-FILE at top level.
# Stars are re-leveled to fit. TARGET-FILE is created when missing. Both files are saved.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -lt 3 || $# -gt 4 ]]; then
  printf '%s\n' "Usage: refile-heading.sh FILE TITLE TARGET-FILE [TARGET-HEADING]" >&2
  exit 2
fi
file=$1
title=$2
target_file=$3
target_heading=${4:-}
if [[ ! -f ${file} ]]; then
  printf '%s\n' "No such file: ${file}" >&2
  exit 1
fi
export KOS_REFILE_FILE=${file}
export KOS_REFILE_TITLE=${title}
export KOS_REFILE_TARGET_FILE=${target_file}
export KOS_REFILE_TARGET_HEADING=${target_heading}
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
  (condition-case err (let* ((src (find-file-noselect (getenv "KOS_REFILE_FILE")))
         (dst (find-file-noselect (expand-file-name (getenv "KOS_REFILE_TARGET_FILE"))))
         (title (getenv "KOS_REFILE_TITLE"))
         (thead (getenv "KOS_REFILE_TARGET_HEADING")))
    (dolist (b (list src dst))
      (with-current-buffer b (unless (derived-mode-p (quote org-mode)) (org-mode))))
    (let ((spos (with-current-buffer src (kos-find-heading title)))
          (tpos (unless (string-empty-p thead)
                  (with-current-buffer dst (kos-find-heading thead)))))
      (when (and tpos (eq src dst))
        (with-current-buffer src
          (save-excursion
            (goto-char spos)
            (when (and (>= tpos spos) (< tpos (save-excursion (org-end-of-subtree t t) (point))))
              (error "Target heading %s is inside the subtree being moved" thead)))))
      (with-current-buffer src
        (goto-char spos)
        (org-back-to-heading t)
        (let ((inhibit-message t)) (org-cut-subtree)))
      (with-current-buffer dst
        (if (string-empty-p thead)
            (progn
              (goto-char (point-max))
              (unless (or (bobp) (bolp)) (insert "\n"))
              (org-paste-subtree 1))
          (goto-char (kos-find-heading thead))
          (let ((level (org-current-level)))
            (org-end-of-subtree t t)
            (unless (bolp) (insert "\n"))
            (org-paste-subtree (1+ level))))
        (unless (or (bobp) (bolp)) (insert "\n"))))
    (save-some-buffers t))
    (error (message "refile-heading: %s" (error-message-string err)) (kill-emacs 1))))'
