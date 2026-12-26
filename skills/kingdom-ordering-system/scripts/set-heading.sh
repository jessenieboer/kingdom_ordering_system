#!/usr/bin/env bash
# Modify org headings' todo state, tags, priority cookie, property, or date by exact title.
# Usage: set-heading.sh todo FILE TITLE STATE
#        set-heading.sh todo FILE --titles-stdin STATE
#        set-heading.sh tag FILE TITLE [--remove] TAG [TAG ...]
#        set-heading.sh priority FILE TITLE PRIORITY
#        set-heading.sh priority FILE --titles-stdin PRIORITY
#        set-heading.sh property FILE TITLE PROPERTY VALUE
#        set-heading.sh property FILE TITLE --delete PROPERTY
#        set-heading.sh property FILE TITLE --ensure-id
#        set-heading.sh property FILE TITLE --add|--remove PROPERTY ITEM
#        set-heading.sh date FILE TITLE TYPE DATE [TIME] [REPEATER] [WARNING] [--to DATE [TIME]]
# A <title> is the heading text without stars, todo state, or tags.
# Subcommands:
#   todo      STATE is a todo keyword the file defines (TODO or DONE by default), or none.
#   tag       TAG may start with @ (context) or # (worker); all tags are checked before changing.
#   priority  PRIORITY is A, B, or C (with or without [# ]), or none to clear the cookie.
#             none on a heading that has no cookie succeeds and changes nothing.
#   --titles-stdin  (todo and priority only) TITLE is the literal --titles-stdin: read one title
#             per line from stdin and apply the change to every one in a single Emacs pass.
#             Every title is checked first; if any is missing or duplicated, nothing changes.
#   property  prints the new value (the ID for --ensure-id); nothing when deleted. Setting or
#             adding to dependencies also removes local #<worker> tags. Re-attaches detached
#             :PROPERTIES: drawers.
#   date      TYPE is timestamp, scheduled, or deadline. DATE is YYYY-MM-DD, TIME is HH:MM or
#             HH:MM-HH:MM, REPEATER is +1w/++1d/.+1m, WARNING is -5d/--2d. --to DATE [TIME]
#             makes a date range (timestamp only). Optional args are recognized by shape.
# Requires: bash 4.4+, emacs (and GNU date for the date subcommand).
# Exit codes: 0 success, 1 missing file or Emacs error, 2 bad usage or invalid argument.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' \
    "Usage: set-heading.sh todo FILE TITLE STATE" \
    "       set-heading.sh todo FILE --titles-stdin STATE" \
    "       set-heading.sh tag FILE TITLE [--remove] TAG [TAG ...]" \
    "       set-heading.sh priority FILE TITLE PRIORITY" \
    "       set-heading.sh priority FILE --titles-stdin PRIORITY" \
    "       set-heading.sh property FILE TITLE PROPERTY VALUE" \
    "       set-heading.sh property FILE TITLE --delete PROPERTY" \
    "       set-heading.sh property FILE TITLE --ensure-id" \
    "       set-heading.sh property FILE TITLE --add|--remove PROPERTY ITEM" \
    "       set-heading.sh date FILE TITLE TYPE DATE [TIME] [REPEATER] [WARNING] [--to DATE [TIME]]" >&2
  exit 2
}

# Read the titles for a todo/priority run: the single TITLE, or one per line of stdin
# when TITLE is --titles-stdin. Sets titles_text (newline-separated).
read_titles() {
  titles_text=
  if [[ $1 == "--titles-stdin" ]]; then
    local line
    while IFS= read -r line || [[ -n $line ]]; do
      [[ -n $line ]] || continue
      titles_text+="$line"$'\n'
    done
    [[ -n $titles_text ]] || fail_usage "--titles-stdin: no titles on stdin"
  else
    titles_text=$1
  fi
}

[[ $# -ge 1 ]] || usage
sub=$1
shift
require_emacs

case "${sub}" in
  todo)
    [[ $# -eq 3 ]] || usage
    file=$1 title=$2 value=$3
    require_file "${file}"
    read_titles "${title}"
    export KOS_SET_FILE=${file} KOS_SET_TITLES=${titles_text} KOS_SET_VALUE=${value}
    emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
      (require (quote org))
      (kos-batch-init)
      (condition-case err
          (let ((file (getenv "KOS_SET_FILE"))
                (titles (split-string (or (getenv "KOS_SET_TITLES") "") "\n" t))
                (value (getenv "KOS_SET_VALUE"))
                (inhibit-message t))
            (find-file file)
            (org-mode)
            (unless (or (string-equal (downcase value) "none") (member value org-todo-keywords-1))
              (error "Unknown todo state %s; use one of %s, or none"
                     value (mapconcat (function identity) org-todo-keywords-1 ", ")))
            (dolist (title titles)
              (when (member title (cdr (member title titles)))
                (error "Title given twice: %s" title)))
            (dolist (title titles)
              (goto-char (kos-find-heading title))
              (org-back-to-heading t)
              (if (string-equal (downcase value) "none")
                  (org-todo (quote none))
                (org-todo value)))
            (save-buffer))
        (error (message "set-heading todo: %s" (error-message-string err)) (kill-emacs 1))))'
    ;;

  tag)
    [[ $# -ge 3 ]] || usage
    file=$1 title=$2
    if [[ $3 == "--remove" ]]; then
      [[ $# -ge 4 ]] || usage
      op=remove
      shift 3
    else
      op=add
      shift 2
    fi
    require_file "${file}"
    tags=
    for tag in "$@"; do
      tags+="x${tag}"$'\n'
    done
    export KOS_SET_FILE=${file} KOS_SET_TITLE=${title} KOS_SET_OP=${op} KOS_SET_TAGS=${tags}
    emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
      (require (quote org))
      (kos-batch-init)
      (condition-case err
          (let ((file (getenv "KOS_SET_FILE"))
                (title (getenv "KOS_SET_TITLE"))
                (remove (string-equal (getenv "KOS_SET_OP") "remove"))
                (raw-tags (mapcar (lambda (tag) (substring tag 1))
                                  (split-string (or (getenv "KOS_SET_TAGS") "") "\n" t)))
                (inhibit-message t)
                tags)
            (setq tags (mapcar (function kos-clean-tag) raw-tags))
            (find-file file)
            (org-mode)
            (goto-char (kos-find-heading title))
            (org-back-to-heading t)
            (dolist (tag tags)
              (org-toggle-tag tag (if remove (quote off) (quote on))))
            (save-buffer))
        (error (message "set-heading tag: %s" (error-message-string err)) (kill-emacs 1))))'
    ;;

  priority)
    [[ $# -eq 3 ]] || usage
    file=$1 title=$2 value=$3
    require_file "${file}"
    read_titles "${title}"
    export KOS_SET_FILE=${file} KOS_SET_TITLES=${titles_text} KOS_SET_VALUE=${value}
    emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
      (require (quote org))
      (kos-batch-init)
      (condition-case err
          (let ((file (getenv "KOS_SET_FILE"))
                (titles (split-string (or (getenv "KOS_SET_TITLES") "") "\n" t))
                (p (kos-normalize-priority (getenv "KOS_SET_VALUE") t))
                (inhibit-message t))
            (find-file file)
            (org-mode)
            (dolist (title titles)
              (when (member title (cdr (member title titles)))
                (error "Title given twice: %s" title)))
            (dolist (title titles)
              (goto-char (kos-find-heading title))
              (org-back-to-heading t)
              (cond
               ((not (string-equal p "NONE")) (org-priority (string-to-char p)))
               ;; Removing an absent cookie is a no-op, not an error.
               ((nth 3 (org-heading-components)) (org-priority (quote remove)))))
            (when (buffer-modified-p) (save-buffer)))
        (error (message "set-heading priority: %s" (error-message-string err)) (kill-emacs 1))))'
    ;;

  property)
    if [[ $# -eq 3 && $3 == "--ensure-id" ]]; then
      op=ensure-id prop=ID value=
    elif [[ $# -eq 4 && $3 == "--delete" ]]; then
      op=delete prop=$4 value=
    elif [[ $# -eq 5 && ( $3 == "--add" || $3 == "--remove" ) ]]; then
      op=${3#--} prop=$4 value=$5
    elif [[ $# -eq 4 && $3 != --* ]]; then
      op=set prop=$3 value=$4
    else
      usage
    fi
    file=$1 title=$2
    require_file "${file}"
    export KOS_SET_FILE=${file} KOS_SET_TITLE=${title} KOS_SET_OP=${op} KOS_SET_PROP=${prop} KOS_SET_VALUE=${value}
    emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
      (require (quote org))
      (require (quote org-id))
      (kos-batch-init)
      (defun kos-list (prop) (split-string (or (org-entry-get nil prop) "") nil t))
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
                       (kos-list prop))
              (kos-strip-worker-tags))
            (setq result (if (string-equal op "ensure-id") (org-entry-get nil "ID") (org-entry-get nil prop)))
            (save-buffer)
            (when result (princ (concat result "\n"))))
        (error (message "set-heading property: %s" (error-message-string err)) (kill-emacs 1))))'
    ;;

  date)
    [[ $# -ge 4 ]] || usage
    file=$1 title=$2 type=$3 date=$4
    time='' repeater='' warning='' to_date='' to_time=''
    err_date() { fail_usage "$*"; }
    i=5
    while [[ ${i} -le $# ]]; do
      arg=${!i}
      if [[ ${arg} == "--to" ]]; then
        [[ -z ${to_date} ]] || err_date "duplicate --to"
        i=$((i + 1))
        [[ ${i} -le $# ]] || err_date "--to needs a DATE (YYYY-MM-DD)"
        to_date=${!i}
        if [[ $((i + 1)) -le $# ]]; then
          nxt=$((i + 1))
          if [[ ${!nxt} =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]; then
            to_time=${!nxt}
            i=${nxt}
          fi
        fi
      elif [[ ${arg} =~ ^([01][0-9]|2[0-3]):[0-5][0-9](-([01][0-9]|2[0-3]):[0-5][0-9])?$ ]]; then
        [[ -z ${time} ]] || err_date "duplicate time"
        time=${arg}
      elif [[ ${arg} =~ ^(\.\+|\+\+|\+)[0-9]+[hdwmy]$ ]]; then
        [[ -z ${repeater} ]] || err_date "duplicate repeater"
        repeater=${arg}
      elif [[ ${arg} =~ ^--?[0-9]+[hdwmy]$ ]]; then
        [[ -z ${warning} ]] || err_date "duplicate warning"
        warning=${arg}
      else
        err_date "unexpected argument: ${arg}"
      fi
      i=$((i + 1))
    done
    case ${type} in
      timestamp | scheduled | deadline) ;;
      *) err_date "type must be timestamp, scheduled, or deadline" ;;
    esac
    require_file "${file}"
    export KOS_DATE_FILE=${file} KOS_DATE_TITLE=${title} KOS_DATE_TYPE=${type}
    export KOS_DATE_DATE=${date} KOS_DATE_TIME=${time} KOS_DATE_REPEATER=${repeater}
    export KOS_DATE_WARNING=${warning} KOS_DATE_TO_DATE=${to_date} KOS_DATE_TO_TIME=${to_time}
    emacs -Q --batch --load "${lib_dir}/org-heading.el" --load "${lib_dir}/org-date.el" --eval '(progn
      (require (quote org))
      (kos-batch-init)
      (condition-case err
          (let ((spec (kos-validate-date-spec
                       (getenv "KOS_DATE_TYPE")
                       (getenv "KOS_DATE_DATE")
                       (getenv "KOS_DATE_TIME")
                       (getenv "KOS_DATE_REPEATER")
                       (getenv "KOS_DATE_WARNING")
                       (getenv "KOS_DATE_TO_DATE")
                       (getenv "KOS_DATE_TO_TIME")
                       (lambda (fmt &rest args)
                         (message "set-heading date: %s" (apply (function format) fmt args))
                         (kill-emacs 2)))))
            (find-file (getenv "KOS_DATE_FILE"))
            (org-mode)
            (goto-char (kos-find-heading (getenv "KOS_DATE_TITLE")))
            (org-back-to-heading t)
            (kos-apply-date spec)
            (save-buffer))
        (error (message "set-heading date: %s" (error-message-string err)) (kill-emacs 1))))'
    ;;

  *) usage ;;
esac
