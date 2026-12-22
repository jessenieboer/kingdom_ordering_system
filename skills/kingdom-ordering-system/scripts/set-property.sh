#!/usr/bin/env bash
# Set, delete, or list-edit one property of one org heading by exact title (no stars, todo state, or tags).
# Usage: set-property.sh FILE TITLE PROPERTY VALUE       set PROPERTY to VALUE
#        set-property.sh FILE TITLE --delete PROPERTY    delete PROPERTY (and the drawer if it becomes empty)
#        set-property.sh FILE TITLE --ensure-id          give the heading a UUID :ID: if it has none; print the ID
#        set-property.sh FILE TITLE --add PROPERTY ITEM     add ITEM to a space-separated list property (no duplicate)
#        set-property.sh FILE TITLE --remove PROPERTY ITEM  remove ITEM from a list property (delete it if empty)
# PROPERTY is a property name such as ID or dependencies; ITEM is one word, such as an org ID.
# A :PROPERTIES: drawer separated from its heading (or planning line) by blank lines, or split in two,
# is re-attached directly below the heading or its SCHEDULED:/DEADLINE:/CLOSED: line before the change.
# Prints the new value of the property (the ID for --ensure-id); prints nothing when the property is gone.
# Setting dependencies to a non-empty value, or adding an item to it, also removes the heading's
# local worker tags (tags starting with #), leaving @context and other tags in place.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: set-property.sh FILE TITLE PROPERTY VALUE" \
    "       set-property.sh FILE TITLE --delete PROPERTY" \
    "       set-property.sh FILE TITLE --ensure-id" \
    "       set-property.sh FILE TITLE --add|--remove PROPERTY ITEM" >&2
  exit 2
}
if [[ $# -eq 3 && $3 == "--ensure-id" ]]; then
  op=ensure-id
  prop=ID
  value=
elif [[ $# -eq 4 && $3 == "--delete" ]]; then
  op=delete
  prop=$4
  value=
elif [[ $# -eq 5 && ( $3 == "--add" || $3 == "--remove" ) ]]; then
  op=${3#--}
  prop=$4
  value=$5
elif [[ $# -eq 4 && $3 != --* ]]; then
  op="set"
  prop=$3
  value=$4
else
  usage
fi
file=$1
title=$2
if [[ ! -f ${file} ]]; then
  printf '%s\n' "set-property: No such file: ${file}" >&2
  exit 1
fi
export KOS_SET_FILE=${file}
export KOS_SET_TITLE=${title}
export KOS_SET_OP=${op}
export KOS_SET_PROP=${prop}
export KOS_SET_VALUE=${value}

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-id))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (defun kos-strip-worker-tags ()
    "Remove the local tags starting with # (worker tags) from the heading at point."
    (dolist (tag (org-get-tags nil t))
      (when (string-prefix-p "#" tag)
        (org-toggle-tag tag (quote off)))))
  (defun kos-list (prop)
    (split-string (or (org-entry-get nil prop) "") nil t))
  (defun kos-put-list (prop items)
    (if items
        (org-entry-put nil prop (mapconcat (function identity) items " "))
      (org-entry-delete nil prop)))
  (condition-case err
      (let ((file (getenv "KOS_SET_FILE"))
            (title (getenv "KOS_SET_TITLE"))
            (op (getenv "KOS_SET_OP"))
            (prop (getenv "KOS_SET_PROP"))
            (value (getenv "KOS_SET_VALUE"))
            (inhibit-message t)
            result)
        (unless (string-match-p "\\`[^ \t:\n]+$" prop)
          (error "Invalid property name: %s" prop))
        (when (member op (quote ("add" "remove")))
          (when (or (string-empty-p value) (string-match-p "[ \t\n]" value))
            (error "ITEM must be one non-empty word: %s" value)))
        (when (and (string-equal op "set") (string-match-p "\n" value))
          (error "VALUE cannot contain a newline"))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (kos-reattach-properties)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (cond
         ((string-equal op "set") (org-entry-put nil prop value))
         ((string-equal op "delete") (org-entry-delete nil prop))
         ((string-equal op "ensure-id") (org-id-get-create))
         ((string-equal op "add")
          (let ((items (kos-list prop)))
            (kos-put-list prop (if (member value items) items (append items (list value))))))
         ((string-equal op "remove")
          (kos-put-list prop (delete value (kos-list prop)))))
        ;; A heading with dependencies waits on them, so it carries no worker tag.
        (when (and (member op (quote ("set" "add")))
                   (string-equal (downcase prop) "dependencies")
                   (seq-find (lambda (item) (not (string-empty-p item))) (kos-list prop)))
          (kos-strip-worker-tags))
        (setq result (if (string-equal op "ensure-id") (org-entry-get nil "ID") (org-entry-get nil prop)))
        (save-buffer)
        (when result (princ (concat result "\n"))))
    (error (message "set-property: %s" (error-message-string err)) (kill-emacs 1))))'
