#!/usr/bin/env bash
# Add one new org heading to FILE, at top level or as the last child of an existing heading.
# Usage: add-heading.sh FILE TITLE [OPTION ...]
# Options, in any order:
#   --parent PARENT     add the heading as the last child of PARENT (default: last top-level heading)
#   --todo STATE        give it a todo keyword the file defines (TODO or DONE by default, or #+TODO:)
#   --priority A|B|C    give it a priority cookie (with or without the [# ])
#   --tag TAG           add TAG; may be repeated, and TAG may start with @ (context) or # (worker)
#   --body TEXT         set its body; a newline in TEXT starts a new body line
#   --id                give it a UUID :ID: and print the ID
# TITLE and PARENT are heading text without stars, todo state, or tags. TITLE cannot be empty,
# span more than one line, or already be the title of a heading in FILE, because the other scripts
# find headings by title and fail on duplicates.
# The new heading's :PROPERTIES: drawer, if any, sits directly below it.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: add-heading.sh FILE TITLE [--parent PARENT] [--todo STATE] [--priority A|B|C] [--tag TAG]... [--body TEXT] [--id]" >&2
  exit 2
}
if [[ $# -lt 2 ]]; then
  usage
fi
file=$1
title=$2
shift 2
parent=
todo=
priority=
body=
make_id=
has_parent=
has_todo=
has_priority=
has_body=
tags=
while [[ $# -gt 0 ]]; do
  case $1 in
    --parent | --todo | --priority | --tag | --body)
      [[ $# -ge 2 ]] || usage
      case $1 in
        --parent) [[ -z ${has_parent} ]] || usage; has_parent=1; parent=$2 ;;
        --todo) [[ -z ${has_todo} ]] || usage; has_todo=1; todo=$2 ;;
        --priority) [[ -z ${has_priority} ]] || usage; has_priority=1; priority=$2 ;;
        --body) [[ -z ${has_body} ]] || usage; has_body=1; body=$2 ;;
        --tag) tags+="x$2"$'\n' ;;
      esac
      shift 2
      ;;
    --id)
      [[ -z ${make_id} ]] || usage
      make_id=1
      shift
      ;;
    *) usage ;;
  esac
done
if [[ ! -f ${file} ]]; then
  printf '%s\n' "add-heading: No such file: ${file}" >&2
  exit 1
fi
export KOS_ADD_FILE=${file}
export KOS_ADD_TITLE=${title}
export KOS_ADD_PARENT=${parent}
export KOS_ADD_HAS_PARENT=${has_parent}
export KOS_ADD_TODO=${todo}
export KOS_ADD_HAS_TODO=${has_todo}
export KOS_ADD_PRIORITY=${priority}
export KOS_ADD_TAGS=${tags}
export KOS_ADD_BODY=${body}
export KOS_ADD_HAS_BODY=${has_body}
export KOS_ADD_ID=${make_id}

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-id))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (defun kos-heading-count (title)
    (let ((n 0))
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward org-heading-regexp nil t)
          (when (string-equal (org-get-heading t t t t) title)
            (setq n (1+ n)))))
      n))
  (defun kos-env (name) (or (getenv name) ""))
  (defun kos-set-p (name) (not (string-empty-p (kos-env name))))
  (condition-case err
      (let* ((file (getenv "KOS_ADD_FILE"))
             (title (kos-env "KOS_ADD_TITLE"))
             (todo (kos-env "KOS_ADD_TODO"))
             (priority (kos-env "KOS_ADD_PRIORITY"))
             (tags (mapcar (lambda (tag) (string-trim (substring tag 1) ":+" ":+"))
                           (split-string (kos-env "KOS_ADD_TAGS") "\n" t)))
             (body (kos-env "KOS_ADD_BODY"))
             (inhibit-message t)
             (p (upcase (if (and (> (length priority) 3) (string-prefix-p "[#" priority) (string-suffix-p "]" priority))
                            (substring priority 2 -1)
                          priority)))
             level)
        (when (or (string-empty-p (string-trim title)) (string-match-p "\n" title))
          (error "TITLE must be a non-empty single line: %s" title))
        (dolist (tag tags)
          (when (or (string-empty-p tag) (not (string-match-p (rx bos (one-or-more (any alnum "_@#%")) eos) tag)))
            (error "Invalid tag: %s" tag)))
        (when (and (kos-set-p "KOS_ADD_PRIORITY") (not (member p (quote ("A" "B" "C")))))
          (error "Priority must be A, B, or C: %s" priority))
        (find-file file)
        (org-mode)
        (when (and (kos-set-p "KOS_ADD_HAS_TODO") (not (member todo org-todo-keywords-1)))
          (error "Unknown todo state %s; use one of %s" todo (mapconcat (function identity) org-todo-keywords-1 ", ")))
        (when (> (kos-heading-count title) 0)
          (error "A heading titled %s already exists in %s" title (buffer-name)))
        (if (kos-set-p "KOS_ADD_HAS_PARENT")
            (progn
              (goto-char (kos-find-heading (kos-env "KOS_ADD_PARENT")))
              (org-back-to-heading t)
              (setq level (1+ (org-current-level)))
              (org-end-of-subtree t t))
          (setq level 1)
          (goto-char (point-max)))
        (unless (or (bobp) (bolp)) (insert "\n"))
        (let ((start (point)))
          (insert (make-string level ?*) " " title "\n")
          (goto-char start)
          (unless (string-equal (org-get-heading t t t t) title)
            (error "TITLE cannot be stored as a heading title: %s" title))
          (when (kos-set-p "KOS_ADD_HAS_TODO") (org-todo todo))
          (when (kos-set-p "KOS_ADD_PRIORITY") (org-priority (string-to-char p)))
          (dolist (tag tags) (org-toggle-tag tag (quote on)))
          (when (kos-set-p "KOS_ADD_ID") (org-id-get-create))
          (when (kos-set-p "KOS_ADD_HAS_BODY")
            (org-end-of-meta-data t)
            (unless (bolp) (insert "\n"))
            (insert body)
            (unless (bolp) (insert "\n")))
          (goto-char start)
          (when (kos-set-p "KOS_ADD_ID") (princ (concat (org-entry-get nil "ID") "\n"))))
        (save-buffer))
    (error (message "add-heading: %s" (error-message-string err)) (kill-emacs 1))))'
