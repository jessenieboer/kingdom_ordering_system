#!/usr/bin/env bash
# Promote org headings to next actions: mark them TODO and clear their priority cookies.
# Usage: promote-todo.sh [--force] FILE TITLE [TITLE ...]
#        promote-todo.sh [--force] FILE --titles-stdin
# Marks each heading TODO and removes its priority cookie (nothing to remove is fine), in one Emacs pass.
# A heading with its own :dependencies: is blocked: it is skipped and "blocked: TITLE" is printed,
# and the script exits 1 after promoting the others. --force promotes blocked headings too.
# Prints "promoted<TAB>TITLE" for each heading changed. Every title is checked first (missing,
# duplicated in FILE, or listed twice); if a check fails, nothing changes.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file, Emacs error, or a blocked heading skipped, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: promote-todo.sh [--force] FILE TITLE [TITLE ...]" \
    "       promote-todo.sh [--force] FILE --titles-stdin" >&2
  exit 2
}

force=
if [[ $# -ge 1 && $1 == "--force" ]]; then
  force=1
  shift
fi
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
export KOS_PROMOTE_FILE=${file} KOS_PROMOTE_TITLES=${titles_text} KOS_PROMOTE_FORCE=${force}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let ((titles (split-string (or (getenv "KOS_PROMOTE_TITLES") "") "\n" t))
            (force (not (string-empty-p (or (getenv "KOS_PROMOTE_FORCE") ""))))
            (inhibit-message t)
            (blocked nil)
            (changed nil))
        (find-file (getenv "KOS_PROMOTE_FILE"))
        (org-mode)
        (unless (member "TODO" org-todo-keywords-1)
          (error "This file does not define the TODO state"))
        (dolist (title titles)
          (when (member title (cdr (member title titles)))
            (error "Title given twice: %s" title)))
        (dolist (title titles) (kos-find-heading title))
        (dolist (title titles)
          (goto-char (kos-find-heading title))
          (org-back-to-heading t)
          (let ((dep (org-entry-get (point) "dependencies")))
            (if (and (not force) dep (not (string-empty-p (string-trim dep))))
                (push title blocked)
              (unless (string-equal (org-get-todo-state) "TODO")
                (org-todo "TODO")
                (setq changed t))
              (goto-char (kos-find-heading title))
              (org-back-to-heading t)
              (when (nth 3 (org-heading-components))
                (org-priority (quote remove))
                (setq changed t))
              (princ (format "promoted\t%s\n" title)))))
        (when (and changed (buffer-modified-p)) (save-buffer))
        (dolist (title (nreverse blocked))
          (princ (format "blocked: %s\n" title)))
        (when blocked (kill-emacs 1)))
    (error (message "promote-todo: %s" (error-message-string err)) (kill-emacs 1))))'
