#!/usr/bin/env bash
# Set or clear the todo state of one org heading by exact title (no stars, todo state, or tags).
# Usage: set-todo.sh FILE TITLE STATE
# STATE is a todo keyword the file defines (TODO or DONE by default, or its #+TODO: keywords),
# or none to clear the todo state.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: set-todo.sh FILE TITLE STATE" >&2
  exit 2
fi
file=$1
title=$2
value=$3
if [[ ! -f ${file} ]]; then
  printf '%s\n' "set-todo: No such file: ${file}" >&2
  exit 1
fi
export KOS_SET_FILE=${file}
export KOS_SET_TITLE=${title}
export KOS_SET_VALUE=${value}

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (condition-case err
      (let ((file (getenv "KOS_SET_FILE"))
            (title (getenv "KOS_SET_TITLE"))
            (value (getenv "KOS_SET_VALUE"))
            (inhibit-message t))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (cond
         ((string-equal (downcase value) "none") (org-todo (quote none)))
         ((member value org-todo-keywords-1) (org-todo value))
         (t (error "Unknown todo state %s; use one of %s, or none"
                   value (mapconcat (function identity) org-todo-keywords-1 ", "))))
        (save-buffer))
    (error (message "set-todo: %s" (error-message-string err)) (kill-emacs 1))))'
