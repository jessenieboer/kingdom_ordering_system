#!/usr/bin/env bash
# Refile org headings' subtrees by exact title (no stars, todo state, or tags).
# Usage: refile-heading.sh FILE TITLE TARGET-FILE [TARGET-HEADING]
#        refile-heading.sh FILE --titles-stdin TARGET-FILE [TARGET-HEADING]
#        refile-heading.sh FILE TITLE [TITLE ...] -- TARGET-FILE [TARGET-HEADING]
# With TARGET-HEADING the subtree becomes its last child; without, it goes to the end of TARGET-FILE at top level.
# Stars are re-leveled to fit. TARGET-FILE is created when missing. Both files are saved.
# --titles-stdin reads one title per line from stdin and refiles them all to the same target in one
# Emacs pass, in the order given. Every title is checked first (missing, duplicated in FILE, listed
# twice, one listed heading inside another, or TARGET-HEADING inside a listed subtree); if a check
# fails, nothing changes.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: refile-heading.sh FILE TITLE TARGET-FILE [TARGET-HEADING]" \
    "       refile-heading.sh FILE --titles-stdin TARGET-FILE [TARGET-HEADING]" \
    "       refile-heading.sh FILE TITLE [TITLE ...] -- TARGET-FILE [TARGET-HEADING]" >&2
  exit 2
}

# Two forms: FILE TITLE TARGET-FILE [TARGET-HEADING] (or --titles-stdin as TITLE), and
# FILE TITLE [TITLE ...] -- TARGET-FILE [TARGET-HEADING] with "--" before the target.
[[ $# -ge 1 ]] || usage
file=$1
sep=-1
for ((i = 2; i < $#; i++)); do
  if [[ ${!i} == "--" ]]; then sep=$i; break; fi
done
if [[ ${sep} -ge 0 ]]; then
  rest=$(($# - sep))
  [[ ${rest} -ge 1 && ${rest} -le 2 && ${sep} -ge 3 ]] || usage
  read_titles auto "${@:2:sep-2}"
  target_file=${*:sep+1:1}
  target_heading=${*:sep+2:1}
else
  [[ $# -ge 3 && $# -le 4 ]] || usage
  title=$2 target_file=$3 target_heading=${4:-}
  if [[ ${title} == "--titles-stdin" ]]; then read_titles stdin; else read_titles positional "${title}"; fi
fi
require_emacs
require_file "${file}"
export KOS_REFILE_FILE=${file} KOS_REFILE_TITLES=${titles_text}
export KOS_REFILE_TARGET_FILE=${target_file} KOS_REFILE_TARGET_HEADING=${target_heading}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let* ((src (find-file-noselect (getenv "KOS_REFILE_FILE")))
             (dst (find-file-noselect (expand-file-name (getenv "KOS_REFILE_TARGET_FILE"))))
             (titles (split-string (or (getenv "KOS_REFILE_TITLES") "") "\n" t))
             (thead (getenv "KOS_REFILE_TARGET_HEADING"))
             spans)
        (dolist (b (list src dst))
          (with-current-buffer b (unless (derived-mode-p (quote org-mode)) (org-mode))))
        (dolist (title titles)
          (when (member title (cdr (member title titles)))
            (error "Title given twice: %s" title)))
        (with-current-buffer src
          (dolist (title titles)
            (let ((pos (kos-find-heading title)))
              (push (cons pos (save-excursion (goto-char pos) (org-end-of-subtree t t) (point))) spans)))
          (setq spans (sort spans (lambda (a b) (< (car a) (car b)))))
          (let ((rest spans))
            (while (cdr rest)
              (when (< (car (cadr rest)) (cdar rest))
                (error "One listed heading is inside another listed heading"))
              (setq rest (cdr rest))))
          (unless (or (null thead) (string-empty-p thead))
            (let ((tpos (if (eq src dst)
                            (kos-find-heading thead)
                          (with-current-buffer dst (kos-find-heading thead)))))
              (when (eq src dst)
                (dolist (span spans)
                  (when (and (>= tpos (car span)) (< tpos (cdr span)))
                    (error "Target heading %s is inside the subtree being moved" thead)))))))
        (dolist (title titles)
          (kos-refile-subtree src (with-current-buffer src (kos-find-heading title)) dst thead))
        (save-some-buffers t))
    (error (message "refile-heading: %s" (error-message-string err)) (kill-emacs 1))))'
