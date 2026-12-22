#!/usr/bin/env bash
# Deterministic pre-pass for map-dependencies steps 2 and 3.1 under one top-level.
# Usage: clean-dependencies.sh KOS-ROOT TOP-LEVEL
# KOS-ROOT is the kos-root directory. TOP-LEVEL is the kos-root itself (KOS-ROOT, or .), or a kingdom,
# region, or benefits file under it, given relative to KOS-ROOT or as a path.
# 1. Archives every DONE heading under TOP-LEVEL (skipping inbox/ and archive files) into its file's
#    archive file, as archive-heading.sh does (org-archive-subtree).
# 2. For every open TODO heading under TOP-LEVEL, looks up each ID in its :dependencies: property
#    across KOS-ROOT, including *_archive files and skipping inbox/:
#    - the ID's heading is DONE or in an archive file -> drops the ID (and :dependencies: if empty);
#    - the ID's heading is TODO without a [#A] cookie -> sets its cookie to [#A];
#    - no heading has the ID -> leaves it and reports it.
#    A heading that is neither DONE nor TODO keeps its place in the list and is not promoted.
# 3. Removes the local worker tags (tags starting with #) from every open heading under TOP-LEVEL
#    whose :dependencies: is still non-empty, leaving @context and other tags in place.

# A :dependencies: drawer detached by blank lines is re-attached below the heading or planning line.
# Output, one tab-separated record per line, paths relative to KOS-ROOT:
#   archived<TAB>FILE<TAB>TITLE
#   dropped<TAB>FILE<TAB>TITLE<TAB>ID<TAB>done|archived
#   promoted<TAB>FILE<TAB>TITLE<TAB>ID
#   unresolved<TAB>FILE<TAB>TITLE<TAB>ID
#   untagged<TAB>FILE<TAB>TITLE<TAB>TAG
#   duplicate-id<TAB>ID<TAB>FILE<TAB>FILE...
#   todo<TAB>FILE<TAB>TITLE<TAB>ID-or--<TAB>DEPENDENCIES-or--
# The todo records list every open TODO heading under TOP-LEVEL after the changes.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing path or Emacs error, 2 bad usage or TOP-LEVEL outside KOS-ROOT or in inbox/.
set -Eeuo pipefail
shopt -s inherit_errexit

if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: clean-dependencies.sh KOS-ROOT TOP-LEVEL" >&2
  exit 2
fi

prog=$(basename "$0" .sh)
fail() { printf '%s\n' "${prog}: $1" >&2; exit "${2:-1}"; }

[[ -d $1 ]] || fail "No such kos-root directory: $1"
root=$(cd "$1" && pwd -P)
top=$2
if [[ ${top} == "." || -z ${top} ]]; then
  topdir=${root}
elif [[ ${top} == /* ]]; then
  topdir=${top}
else
  topdir=${root}/${top}
fi
[[ -e ${topdir} ]] || fail "No such top-level: $2"
if [[ -d ${topdir} ]]; then topdir=$(cd "${topdir}" && pwd -P); else topdir=$(cd "$(dirname "${topdir}")" && pwd -P)/$(basename "${topdir}"); fi
[[ ${topdir} == "${root}" || ${topdir} == "${root}/"* ]] || fail "TOP-LEVEL is outside the kos-root: $2" 2
rel=${topdir#"${root}"}
rel=${rel#/}
[[ ${rel} != inbox && ${rel} != inbox/* ]] || fail "inbox is not a domain" 2

export KOS_CLEAN_ROOT=${root}
export KOS_CLEAN_TOP=${topdir}

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-archive))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (defvar kos-root (directory-file-name (file-truename (getenv "KOS_CLEAN_ROOT"))))
  (defvar kos-top (directory-file-name (file-truename (getenv "KOS_CLEAN_TOP"))))
  (defun kos-rel (file)
    (let ((f (file-truename file)))
      (if (string-prefix-p (concat kos-root "/") f) (substring f (1+ (length kos-root))) f)))
  (defun kos-inbox-p (file)
    (string-prefix-p "inbox/" (kos-rel file)))
  (defun kos-done-keywords (file)
    (or (buffer-local-value (quote org-done-keywords) (find-file-noselect file)) (quote ("DONE"))))
  (defun kos-archive-p (file)
    (string-suffix-p "_archive" file))
  (defun kos-files (regexp)
    (sort (seq-remove (lambda (f) (or (string-prefix-p ".#" (file-name-nondirectory f)) (kos-inbox-p f)))
                      (directory-files-recursively kos-root regexp))
          (function string-lessp)))
  (defun kos-top-files ()
    (if (file-directory-p kos-top)
        (seq-remove (lambda (f) (kos-archive-p f))
                    (if (string-equal kos-top kos-root)
                        (kos-files "[.]org$")
                      (seq-remove (lambda (f) (string-prefix-p ".#" (file-name-nondirectory f)))
                                  (directory-files-recursively kos-top "[.]org$"))))
      (list kos-top)))
  (defun kos-goto-index (file index)
    "Visit FILE and move point to the INDEX-th heading (0-based)."
    (set-buffer (find-file-noselect file))
    (goto-char (point-min))
    (unless (looking-at org-heading-regexp)
      (re-search-forward org-heading-regexp nil t)
      (org-back-to-heading t))
    (dotimes (_ index)
      (forward-line 1)
      (unless (re-search-forward org-heading-regexp nil t)
        (error "Heading index %d not found in %s" index file)))
    (org-back-to-heading t))
  (defun kos-headings (file)
    "Return records (FILE MARKER TITLE TODO PRIORITY-COOKIE ID) for each heading in FILE."
    (with-current-buffer (find-file-noselect file)
      (org-mode)
      (let (out (idx -1))
        (org-with-wide-buffer
         (goto-char (point-min))
         (while (re-search-forward org-heading-regexp nil t)
           (org-back-to-heading t)
           (push (list file (point-marker)
                       (org-get-heading t t t t)
                       (org-get-todo-state)
                       (org-element-property :priority (org-element-at-point))
                       (org-entry-get nil "ID")
                       (setq idx (1+ idx)) idx)
                 out)
           (forward-line 1)))
        (nreverse out))))
  (defun kos-list-deps ()
    (let ((deps (org-entry-get nil "dependencies")))
      (and deps (not (string-empty-p (string-trim deps))))))
  (defun kos-strip-worker-tags ()
    "Remove the local tags starting with # (worker tags) from the heading at point, returning them."
    (let ((tags (seq-filter (lambda (tag) (string-prefix-p "#" tag)) (org-get-tags nil t))))
      (dolist (tag tags)
        (org-toggle-tag tag (quote off)))
      tags))
  (defun kos-emit (kind &rest fields)
    (princ (mapconcat (function identity) (cons kind fields) "\t"))
    (princ "\n"))
  (condition-case err
      (let ((inhibit-message t)
            (top-files (kos-top-files))
            index)
        ;; 1. Archive DONE headings under TOP-LEVEL, deepest first so a parent archived with its subtree is not revisited.
        (dolist (file top-files)
          (let ((done (seq-filter (lambda (h) (member (nth 3 h) (kos-done-keywords file))) (kos-headings file))))
            (dolist (h (nreverse done))
              (let ((m (nth 1 h)))
                (when (and (marker-position m) (marker-buffer m))
                  (with-current-buffer (marker-buffer m)
                    (goto-char m)
                    (org-back-to-heading t)
                    (when (member (org-get-todo-state) (kos-done-keywords file))
                      (let ((title (org-get-heading t t t t)))
                        (org-archive-subtree)
                        (kos-emit "archived" (kos-rel file) title)))))))))
        ;; Index every heading with an ID across the kos-root, archives included, inbox excluded.
        (dolist (file (kos-files "[.]org\\(_archive\\)?$"))
          (dolist (h (kos-headings file))
            (when (nth 5 h)
              (push h (gethash (nth 5 h) (or index (setq index (make-hash-table :test (quote equal)))))))))
        (unless index (setq index (make-hash-table :test (quote equal))))
        (maphash (lambda (id hs)
                   (when (cdr hs)
                     (apply (function kos-emit) "duplicate-id" id (mapcar (function kos-rel) (delete-dups (mapcar (function car) hs))))))
                 index)
        ;; 2. Clean dependencies of open TODO headings under TOP-LEVEL.
        (dolist (file top-files)
          (dolist (h (kos-headings file))
            (when (and (file-exists-p (nth 0 h)) (string-equal (nth 3 h) "TODO"))
              (progn
                (kos-goto-index (nth 0 h) (nth 6 h))
                (kos-reattach-properties)
                (kos-goto-index (nth 0 h) (nth 6 h))
                (let* ((title (nth 2 h))
                       (deps (split-string (or (org-entry-get nil "dependencies") "") nil t))
                       (keep nil))
                  (dolist (id deps)
                    (let ((targets (gethash id index)))
                      (cond
                       ((not targets)
                        (push id keep)
                        (kos-emit "unresolved" (kos-rel file) title id))
                       (t
                        (let* ((live (seq-remove (lambda (x) (or (kos-archive-p (car x))
                                                                 (member (nth 3 x) (kos-done-keywords (car x)))))
                                                 targets))
                               (target (car (or live targets))))
                          (cond
                           ((not live)
                            (kos-emit "dropped" (kos-rel file) title id
                                      (if (seq-find (lambda (x) (kos-archive-p (car x))) targets) "archived" "done")))
                           (t
                            (push id keep)
                            (when (and (string-equal (nth 3 target) "TODO")
                                       (not (eq (nth 4 target) ?A)))
                              (progn
                                (kos-goto-index (nth 0 target) (nth 6 target))
                                (org-back-to-heading t)
                                (org-priority ?A)
                                (kos-emit "promoted" (kos-rel (nth 0 target)) (nth 2 target) id))))))))))
                  (setq keep (nreverse keep))
                  (unless (equal keep deps)
                    (kos-goto-index (nth 0 h) (nth 6 h))
                    (kos-reattach-properties)
                    (kos-goto-index (nth 0 h) (nth 6 h))
                    (org-back-to-heading t)
                    (if keep
                        (org-entry-put nil "dependencies" (mapconcat (function identity) keep " "))
                      (org-entry-delete nil "dependencies"))))))))
        ;; 3. An open heading with dependencies waits on them, so it carries no worker tag.
        (dolist (file top-files)
          (dolist (h (kos-headings file))
            (unless (member (nth 3 h) (kos-done-keywords file))
              (kos-goto-index (nth 0 h) (nth 6 h))
              (kos-reattach-properties)
              (kos-goto-index (nth 0 h) (nth 6 h))
              (when (kos-list-deps)
                (dolist (tag (kos-strip-worker-tags))
                  (kos-emit "untagged" (kos-rel file) (nth 2 h) tag))))))
        (dolist (buf (buffer-list))
          (when (and (buffer-file-name buf) (buffer-modified-p buf))
            (with-current-buffer buf (save-buffer))))
        ;; 3. List open TODO headings under TOP-LEVEL.
        (dolist (file top-files)
          (dolist (h (kos-headings file))
            (when (string-equal (nth 3 h) "TODO")
              (let ((deps (progn
                            (kos-goto-index (nth 0 h) (nth 6 h))
                            (org-entry-get nil "dependencies"))))
                (kos-emit "todo" (kos-rel file) (nth 2 h) (or (nth 5 h) "-")
                          (if (and deps (not (string-empty-p (string-trim deps)))) deps "-")))))))
    (error (message "clean-dependencies: %s" (error-message-string err)) (kill-emacs 1))))'
