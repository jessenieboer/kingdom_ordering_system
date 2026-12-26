#!/usr/bin/env bash
# Archive org headings by exact title (no stars, todo state, or tags).
# Usage: archive-heading.sh FILE TITLE [TITLE ...]
#        archive-heading.sh FILE --titles-stdin
# Moves each heading's subtree to FILE's archive file, as org-archive-subtree does, and saves both files.
# --titles-stdin reads one title per line from stdin. Several titles are archived in one Emacs pass,
# in file order. Every title is checked first (missing, duplicated in FILE, listed twice, or one
# listed heading inside another listed heading's subtree); if a check fails, nothing changes.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: archive-heading.sh FILE TITLE [TITLE ...]" \
    "       archive-heading.sh FILE --titles-stdin" >&2
  exit 2
}

[[ $# -ge 2 ]] || usage
file=$1
shift
titles_text=
if [[ $# -eq 1 && $1 == "--titles-stdin" ]]; then
  while IFS= read -r line || [[ -n $line ]]; do
    [[ -n $line ]] || continue
    titles_text+="$line"$'\n'
  done
  [[ -n $titles_text ]] || fail_usage "--titles-stdin: no titles on stdin"
else
  for title in "$@"; do
    [[ $title != "--titles-stdin" ]] || usage
    [[ -n $title ]] || fail_usage "Empty title"
    titles_text+="$title"$'\n'
  done
fi
require_emacs
require_file "${file}"
export KOS_ARCHIVE_FILE=${file} KOS_ARCHIVE_TITLES=${titles_text}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-archive))
  (kos-batch-init)
  (condition-case err
      (let ((file (getenv "KOS_ARCHIVE_FILE"))
            (titles (split-string (or (getenv "KOS_ARCHIVE_TITLES") "") "\n" t))
            (inhibit-message t)
            spans)
        (find-file file)
        (org-mode)
        (dolist (title titles)
          (when (member title (cdr (member title titles)))
            (error "Title given twice: %s" title)))
        (dolist (title titles)
          (let ((pos (kos-find-heading title)))
            (push (cons pos (save-excursion (goto-char pos) (org-end-of-subtree t t) (point))) spans)))
        (setq spans (sort spans (lambda (a b) (< (car a) (car b)))))
        (let ((rest spans))
          (while (cdr rest)
            (when (< (car (cadr rest)) (cdar rest))
              (error "One listed heading is inside another listed heading"))
            (setq rest (cdr rest))))
        ;; Archive bottom-up so removing a subtree never moves a heading still to archive.
        (dolist (span (reverse spans))
          (goto-char (car span))
          (org-back-to-heading t)
          (org-archive-subtree))
        (save-some-buffers t))
    (error (message "archive-heading: %s" (error-message-string err)) (kill-emacs 1))))'
