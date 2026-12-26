#!/usr/bin/env bash
# Pre-decision snapshot of one benefits file or a kingdom/region directory: archive DONE headings, then summarize.
# Usage: domain-snapshot.sh FILE-OR-DIR
# A directory is searched recursively for *.org files, skipping inbox/ and *_archive files.
# In a directory, *.org files with no headings are skipped silently, and each processed file's
# records are preceded by a "file<TAB>PATH" line. A single FILE keeps the plain record format.
# Archives every DONE heading (outermost first, so a DONE parent carries its DONE children)
# to the file's archive file, then prints tab-separated records:
#   archived<TAB>TITLE                         (or archived<TAB>none)
#   ab<TAB>LEVEL<TAB>COOKIE<TAB>TITLE<TAB>OUTLINE-PATH<TAB>TAGS-or--      [#A]/[#B] benefits
#   todo<TAB>TITLE<TAB>OUTLINE-PATH<TAB>TAGS-or--                         open TODO headings
#   depends<TAB>TITLE<TAB>OUTLINE-PATH<TAB>DEPENDENCY-IDS                 headings with :dependencies:
#   empty<TAB>COOKIE<TAB>TITLE<TAB>OUTLINE-PATH   [#A]/[#B] benefits with no open TODO on or under them
#                                                 and no :dependencies: of their own (blocked, not empty)
# Benefits exclude headings tagged reference or event (locally or by inheritance).
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing path or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: domain-snapshot.sh FILE-OR-DIR" >&2
  exit 2
fi
target=$1
[[ -e $target ]] || fail "No such file or directory: ${target}"
require_emacs

files=()
dir_mode=
if [[ -d $target ]]; then
  dir_mode=1
  while IFS= read -r -d '' f; do
    files+=("$f")
  done < <(find "${target}" -type f -name '*.org' ! -name '.*' ! -name '*_archive' ! -path '*/inbox/*' -print0 | sort -z)
else
  require_readable_file "${target}"
  files=("${target}")
fi

for f in "${files[@]}"; do
  if [[ -n $dir_mode ]] && ! grep -qE '^\*+ ' "$f"; then
    continue
  fi
  [[ -r $f ]] || fail "Cannot read: $f"
  if [[ -n $dir_mode ]]; then
    printf 'file\t%s\n' "$f"
  fi
  export KOS_SNAP_FILE=$f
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
                    (dep (org-entry-get (point) "dependencies"))
                    (blocked (and dep (not (string-empty-p (string-trim dep))))))
               (when (and benefit cookie (member cookie (quote ("A" "B")))
                          (not (member todo org-done-keywords)))
                 (push (format "ab\t%d\t[#%s]\t%s\t%s\t%s" level cookie title path tagstr) ab)
                 (let ((has-todo (string-equal todo "TODO"))
                       (end (save-excursion (org-end-of-subtree t t) (point))))
                   (save-excursion
                     (while (and (not has-todo) (re-search-forward org-heading-regexp end t))
                       (when (string-equal (org-get-todo-state) "TODO") (setq has-todo t))))
                   (unless (or has-todo blocked)
                     (push (format "empty\t[#%s]\t%s\t%s" cookie title path) empties))))
               (when (string-equal todo "TODO")
                 (push (format "todo\t%s\t%s\t%s" title path tagstr) todos))
               (when blocked
                 (push (format "depends\t%s\t%s\t%s" title path dep) deps)))
             (goto-char (line-end-position))))
          (dolist (group (list ab todos deps empties))
            (dolist (line (nreverse group)) (princ (concat line "\n"))))))
    (error (message "domain-snapshot: %s" (error-message-string err)) (kill-emacs 1))))'
done
