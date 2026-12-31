#!/usr/bin/env bash
# Deterministic pre-pass for map-dependencies steps 2 and 3.1 under one top-level.
# Usage: clean-dependencies.sh [--issues-only] KOS-ROOT TOP-LEVEL
# --issues-only omits todo records whose DEPENDENCIES field is "-" (open TODOs with no
# dependencies); every other record is printed unchanged.
# Output, one tab-separated record per line, paths relative to KOS-ROOT:
#   archived<TAB>FILE<TAB>TITLE
#   dropped<TAB>FILE<TAB>TITLE<TAB>ID<TAB>done|archived
#   promoted<TAB>FILE<TAB>TITLE<TAB>ID
#   unresolved<TAB>FILE<TAB>TITLE<TAB>ID
#   untagged<TAB>FILE<TAB>TITLE<TAB>TAG
#   duplicate-id<TAB>ID<TAB>FILE<TAB>FILE...
#   todo<TAB>FILE<TAB>TITLE<TAB>ID-or--<TAB>DEPENDENCIES-or--
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing path or Emacs error, 2 bad usage or TOP-LEVEL outside KOS-ROOT or in inbox/.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/domain-common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/domain-common.sh"

issues_only=
if [[ ${1:-} == --issues-only ]]; then
  issues_only=1
  shift
fi
if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: clean-dependencies.sh [--issues-only] KOS-ROOT TOP-LEVEL" >&2
  exit 2
fi

require_emacs
kos_root "$1"
top=$2
if [[ ${top} == "." || -z ${top} ]]; then
  topdir=${root}
elif [[ ${top} == /* ]]; then
  topdir=${top}
else
  topdir=${root}/${top}
fi
[[ -e ${topdir} ]] || fail "No such top-level: $2"
if [[ -d ${topdir} ]]; then
  topdir=$(cd "${topdir}" && pwd -P)
else
  topdir=$(cd "$(dirname "${topdir}")" && pwd -P)/$(basename "${topdir}")
fi
[[ ${topdir} == "${root}" || ${topdir} == "${root}/"* ]] || fail "TOP-LEVEL is outside the kos-root: $2" 2
rel=${topdir#"${root}"}
rel=${rel#/}
[[ ${rel} != inbox && ${rel} != inbox/* ]] || fail "inbox is not a domain" 2

export KOS_CLEAN_ROOT=${root} KOS_CLEAN_TOP=${topdir} KOS_CLEAN_ISSUES_ONLY=${issues_only}
# shellcheck disable=SC2154 # lib_dir is set by lib/common.sh, sourced via lib/domain-common.sh
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-archive))
  (kos-batch-init)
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
    "Return records (FILE MARKER TITLE TODO PRIORITY-COOKIE ID INDEX) for each heading in FILE."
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
                       (setq idx (1+ idx)))
                 out)
           (forward-line 1)))
        (nreverse out))))
  (defun kos-list-deps () (kos-dependencies))
  (defvar kos-issues-only (not (string-empty-p (or (getenv "KOS_CLEAN_ISSUES_ONLY") ""))))
  (defun kos-emit (kind &rest fields)
    (unless (and kos-issues-only
                 (string-equal kind "todo")
                 (string-equal (or (car (last fields)) "-") "-"))
      (princ (mapconcat (function identity) (cons kind fields) "\t"))
      (princ "\n")))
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
            (when (string-equal (nth 3 h) "TODO")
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
                            (kos-goto-index (nth 0 target) (nth 6 target))
                            (org-back-to-heading t)
                            (org-priority ?A)
                            (kos-emit "promoted" (kos-rel (nth 0 target)) (nth 2 target) id)))))))))
                (setq keep (nreverse keep))
                (unless (equal keep deps)
                  (kos-goto-index (nth 0 h) (nth 6 h))
                  (kos-reattach-properties)
                  (kos-goto-index (nth 0 h) (nth 6 h))
                  (org-back-to-heading t)
                  (if keep
                      (org-entry-put nil "dependencies" (mapconcat (function identity) keep " "))
                    (org-entry-delete nil "dependencies")))))))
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
        ;; 4. List open TODO headings under TOP-LEVEL.
        (dolist (file top-files)
          (dolist (h (kos-headings file))
            (when (string-equal (nth 3 h) "TODO")
              (let ((deps (progn
                            (kos-goto-index (nth 0 h) (nth 6 h))
                            (org-entry-get nil "dependencies"))))
                (kos-emit "todo" (kos-rel file) (nth 2 h) (or (nth 5 h) "-")
                          (if (kos-dependencies) deps "-")))))))
    (error (message "clean-dependencies: %s" (error-message-string err)) (kill-emacs 1))))'
