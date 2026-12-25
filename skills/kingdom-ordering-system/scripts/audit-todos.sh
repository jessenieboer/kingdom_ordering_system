#!/usr/bin/env bash
# Dependency and TODO-field audit of one benefits file.
# Usage: audit-todos.sh FILE
# Runs clean-dependencies.sh with the kos-root (nearest ancestor of FILE containing inbox/,
# else FILE's directory) and FILE, prints its records unchanged, then one record per open TODO:
#   todo<TAB>TITLE<TAB>OUTLINE-PATH<TAB>workers=<#tags-or--><TAB>contexts=<@tags-or--><TAB>dates=<...or--><TAB>deps=<ids-or-->[<TAB>missing: <fields>]
# Dates list SCHEDULED, DEADLINE, and active timestamps in the heading's own entry.
# missing lists worker, context, and/or date when absent.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"
scripts_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: audit-todos.sh FILE" >&2
  exit 2
fi
file=$1
require_readable_file "${file}"
require_emacs
abs=$(cd "$(dirname "${file}")" && pwd -P)/$(basename "${file}")
d=$(dirname "${abs}")
root=${d}
while [[ ${d} != / ]]; do
  if [[ -d ${d}/inbox ]]; then root=${d}; break; fi
  d=$(dirname "${d}")
done
"${scripts_dir}/clean-dependencies.sh" "${root}" "${abs}"

export KOS_AUDIT_FILE=${abs}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (progn
        (find-file (getenv "KOS_AUDIT_FILE"))
        (org-mode)
        (org-with-wide-buffer
         (goto-char (point-min))
         (while (re-search-forward org-heading-regexp nil t)
           (org-back-to-heading t)
           (when (string-equal (org-get-todo-state) "TODO")
             (let* ((title (org-get-heading t t t t))
                    (path (mapconcat (function identity)
                                     (append (org-get-outline-path) (list title)) " > "))
                    (tags (org-get-tags nil t))
                    (workers (seq-filter (lambda (tg) (string-prefix-p "#" tg)) tags))
                    (contexts (seq-filter (lambda (tg) (string-prefix-p "@" tg)) tags))
                    (dep (org-entry-get (point) "dependencies"))
                    (dates nil)
                    (end (save-excursion (org-end-of-meta-data t) (point)))
                    (entry-end (save-excursion
                                 (outline-next-heading)
                                 (point))))
               (dolist (pair (quote (("SCHEDULED" . "scheduled") ("DEADLINE" . "deadline"))))
                 (let ((v (org-entry-get (point) (car pair))))
                   (when v (push (concat (cdr pair) " " v) dates))))
               (save-excursion
                 (goto-char end)
                 (while (re-search-forward org-ts-regexp-both entry-end t)
                   (let ((ts (match-string-no-properties 0)))
                     (when (string-prefix-p "<" ts) (push (concat "timestamp " ts) dates)))))
               (setq dates (nreverse dates))
               (let ((missing nil))
                 (unless workers (push "worker" missing))
                 (unless contexts (push "context" missing))
                 (unless dates (push "date" missing))
                 (princ (format "todo\t%s\t%s\tworkers=%s\tcontexts=%s\tdates=%s\tdeps=%s"
                                title path
                                (if workers (mapconcat (function identity) workers ",") "--")
                                (if contexts (mapconcat (function identity) contexts ",") "--")
                                (if dates (mapconcat (function identity) dates "; ") "--")
                                (if (and dep (not (string-empty-p dep))) dep "--")))
                 (when missing
                   (princ (format "\tmissing: %s" (mapconcat (function identity) (nreverse missing) ", "))))
                 (princ "\n"))))
           (goto-char (line-end-position)))))
    (error (message "audit-todos: %s" (error-message-string err)) (kill-emacs 1))))'
