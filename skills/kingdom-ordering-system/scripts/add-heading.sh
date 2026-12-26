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
# span more than one line, or already be the title of a heading in FILE.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: add-heading.sh FILE TITLE [--parent PARENT] [--todo STATE] [--priority A|B|C] [--tag TAG]... [--body TEXT] [--id]" >&2
  exit 2
}
[[ $# -ge 2 ]] || usage
file=$1 title=$2
shift 2
parent='' todo='' priority='' body='' make_id=''
has_parent='' has_todo='' has_priority='' has_body='' tags=''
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
      shift 2 ;;
    --id) [[ -z ${make_id} ]] || usage; make_id=1; shift ;;
    *) usage ;;
  esac
done
require_emacs
require_file "${file}"
export KOS_ADD_FILE=${file} KOS_ADD_TITLE=${title} KOS_ADD_PARENT=${parent}
export KOS_ADD_HAS_PARENT=${has_parent} KOS_ADD_TODO=${todo} KOS_ADD_HAS_TODO=${has_todo}
export KOS_ADD_PRIORITY=${priority} KOS_ADD_HAS_PRIORITY=${has_priority}
export KOS_ADD_TAGS=${tags} KOS_ADD_BODY=${body} KOS_ADD_HAS_BODY=${has_body} KOS_ADD_ID=${make_id}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-id))
  (kos-batch-init)
  (defun kos-env (name) (or (getenv name) ""))
  (defun kos-set-p (name) (not (string-empty-p (kos-env name))))
  (condition-case err
      (let* ((file (getenv "KOS_ADD_FILE"))
             (title (kos-env "KOS_ADD_TITLE"))
             (todo (kos-env "KOS_ADD_TODO"))
             (raw-tags (mapcar (lambda (tag) (substring tag 1))
                               (split-string (kos-env "KOS_ADD_TAGS") "\n" t)))
             (body (kos-env "KOS_ADD_BODY"))
             (inhibit-message t)
             (p (when (kos-set-p "KOS_ADD_HAS_PRIORITY")
                  (kos-normalize-priority (kos-env "KOS_ADD_PRIORITY") nil)))
             tags level)
        (when (or (string-empty-p (string-trim title)) (string-match-p "[\n\r]" title))
          (error "TITLE must be a non-empty single line: %s" title))
        (setq tags (mapcar (function kos-clean-tag) raw-tags))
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
          (when p (org-priority (string-to-char p)))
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
