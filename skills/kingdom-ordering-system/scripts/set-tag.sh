#!/usr/bin/env bash
# Add or remove one or more tags on one org heading by exact title (no stars, todo state, or tags).
# Usage: set-tag.sh FILE TITLE TAG [TAG ...]             add each TAG
#        set-tag.sh FILE TITLE --remove TAG [TAG ...]    remove each TAG
# TAG may start with @ (context) or # (worker), with or without the colons.
# Adding a present tag, or removing an absent one, changes nothing.
# Every TAG is checked before any is changed, so an invalid tag leaves the heading as it was.
# A <title> is the heading text without stars, todo state, or tags.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: set-tag.sh FILE TITLE [--remove] TAG [TAG ...]" >&2
  exit 2
}
if [[ $# -lt 3 || ( $3 == "--remove" && $# -lt 4 ) ]]; then
  usage
fi
file=$1
title=$2
if [[ $3 == "--remove" ]]; then
  op=remove
  shift 3
else
  op=add
  shift 2
fi
if [[ ! -f ${file} ]]; then
  printf '%s\n' "set-tag: No such file: ${file}" >&2
  exit 1
fi
tags=
for tag in "$@"; do
  tags+="x${tag}"$'\n'
done
export KOS_SET_FILE=${file}
export KOS_SET_TITLE=${title}
export KOS_SET_OP=${op}
export KOS_SET_TAGS=${tags}
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --eval '(progn
  (require (quote org))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (condition-case err
      (let ((file (getenv "KOS_SET_FILE"))
            (title (getenv "KOS_SET_TITLE"))
            (remove (string-equal (getenv "KOS_SET_OP") "remove"))
            (tags (mapcar (lambda (tag) (string-trim (substring tag 1) ":+" ":+"))
                          (split-string (or (getenv "KOS_SET_TAGS") "") "\n" t)))
            (inhibit-message t))
        (dolist (tag tags)
          (when (or (string-empty-p tag) (not (string-match-p (rx bos (one-or-more (any alnum "_@#%")) eos) tag)))
            (error "Invalid tag: %s" tag)))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (dolist (tag tags)
          (org-toggle-tag tag (if remove (quote off) (quote on))))
        (save-buffer))
    (error (message "set-tag: %s" (error-message-string err)) (kill-emacs 1))))'
