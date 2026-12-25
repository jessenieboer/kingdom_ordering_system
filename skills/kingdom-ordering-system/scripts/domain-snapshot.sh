#!/usr/bin/env bash
# Pre-decision snapshot of one benefits file: archive DONE headings, then summarize.
# Usage: domain-snapshot.sh FILE
# Archives every DONE heading (outermost first, so a DONE parent carries its DONE children)
# to FILE's archive file, then prints tab-separated records:
#   archived<TAB>TITLE                         (or archived<TAB>none)
#   ab<TAB>LEVEL<TAB>COOKIE<TAB>TITLE<TAB>OUTLINE-PATH<TAB>TAGS-or--      [#A]/[#B] benefits
#   todo<TAB>TITLE<TAB>OUTLINE-PATH<TAB>TAGS-or--                         open TODO headings
#   depends<TAB>TITLE<TAB>OUTLINE-PATH<TAB>DEPENDENCY-IDS                 headings with :dependencies:
#   empty<TAB>COOKIE<TAB>TITLE<TAB>OUTLINE-PATH   [#A]/[#B] benefits with no open TODO on or under them
# Benefits exclude headings tagged reference or event (locally or by inheritance).
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: domain-snapshot.sh FILE" >&2
  exit 2
fi
require_readable_file "$1"
require_emacs
export KOS_SNAP_FILE=$1
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-archive))
  (kos-batch-init)
  (condition-case err
      (let ((file (getenv "KOS_SNAP_FILE"))
            (inhibit-message t)
            archived)
        (find-file file)
        (org-mode)
        ;; Archive DONE headings, outermost first.
        (let (again)
          (setq again t)
          (while again
            (setq again nil)
            (org-with-wide-buffer
             (goto-char (point-min))
             (while (and (not again) (re-search-forward org-heading-regexp nil t))
               (org-back-to-heading t)
               (when (member (org-get-todo-state) org-done-keywords)
                 (push (org-get-heading t t t t) archived)
                 (org-archive-subtree)
                 (setq again t))
               (unless again (goto-char (line-end-position))))))
          (when archived (save-some-buffers t)))
        (if archived
            (dolist (tt (nreverse archived)) (princ (format "archived\t%s\n" tt)))
          (princ "archived\tnone\n"))
        (let (ab todos deps empties)
          (org-with-wide-buffer
           (goto-char (point-min))
           (while (re-search-forward org-heading-regexp nil t)
             (org-back-to-heading t)
             (let* ((title (org-get-heading t t t t))
                    (level (org-current-level))
                    (cookie (let ((c (nth 3 (org-heading-components)))) (and c (char-to-string c))))
                    (todo (org-get-todo-state))
                    (tags (org-get-tags nil t))
                    (all-tags (org-get-tags))
                    (benefit (not (or (member "reference" all-tags) (member "event" all-tags))))
                    (path (mapconcat (function identity)
                                     (append (org-get-outline-path) (list title)) " > "))
                    (tagstr (if tags (mapconcat (function identity) tags ",") "--"))
                    (dep (org-entry-get (point) "dependencies")))
               (when (and benefit cookie (member cookie (quote ("A" "B")))
                          (not (member todo org-done-keywords)))
                 (push (format "ab\t%d\t[#%s]\t%s\t%s\t%s" level cookie title path tagstr) ab)
                 (let ((has-todo (string-equal todo "TODO"))
                       (end (save-excursion (org-end-of-subtree t t) (point))))
                   (save-excursion
                     (while (and (not has-todo) (re-search-forward org-heading-regexp end t))
                       (when (string-equal (org-get-todo-state) "TODO") (setq has-todo t))))
                   (unless has-todo
                     (push (format "empty\t[#%s]\t%s\t%s" cookie title path) empties))))
               (when (string-equal todo "TODO")
                 (push (format "todo\t%s\t%s\t%s" title path tagstr) todos))
               (when (and dep (not (string-empty-p dep)))
                 (push (format "depends\t%s\t%s\t%s" title path dep) deps)))
             (goto-char (line-end-position))))
          (dolist (group (list ab todos deps empties))
            (dolist (line (nreverse group)) (princ (concat line "\n"))))))
    (error (message "domain-snapshot: %s" (error-message-string err)) (kill-emacs 1))))'
