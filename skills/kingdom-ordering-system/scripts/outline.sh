#!/usr/bin/env bash
# Print a shallow outline of one org file: headings down to a maximum level, compactly.
# Usage: outline.sh [--max-level N] [--match REGEXP] FILE
# Prints one line per heading at level 1..N (default N=2), in file order:
#   <stars> [TODO] [#P] <title> :<tags>:
# --match REGEXP keeps only headings whose title or tags match REGEXP (Emacs regexp, case-insensitive).
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (bad regexp), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: outline.sh [--max-level N] [--match REGEXP] FILE" >&2
  exit 2
}
max_level=2 match='' file=''
while [[ $# -gt 0 ]]; do
  case $1 in
    --max-level)
      [[ $# -ge 2 ]] || usage
      [[ $2 =~ ^[1-9][0-9]*$ ]] || fail_usage "--max-level needs a positive integer: $2"
      max_level=$2; shift 2 ;;
    --match)
      [[ $# -ge 2 ]] || usage
      match=$2; shift 2 ;;
    -h | --help) usage ;;
    --*) fail_usage "Unknown option: $1" ;;
    *) [[ -z ${file} ]] || usage; file=$1; shift ;;
  esac
done
[[ -n ${file} ]] || usage
require_readable_file "${file}"
require_emacs
export KOS_OUTLINE_FILE=${file} KOS_OUTLINE_MAX=${max_level} KOS_OUTLINE_MATCH=${match}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let ((max-level (string-to-number (getenv "KOS_OUTLINE_MAX")))
            (match (getenv "KOS_OUTLINE_MATCH"))
            (case-fold-search t))
        (when (string-empty-p match) (setq match nil))
        (when match
          (condition-case e (string-match match "")
            (invalid-regexp (error "Bad --match regexp: %s" (cadr e)))))
        (find-file (getenv "KOS_OUTLINE_FILE"))
        (org-mode)
        (org-with-wide-buffer
         (goto-char (point-min))
         (while (re-search-forward org-heading-regexp nil t)
           (org-back-to-heading t)
           (when (<= (org-current-level) max-level)
             (let ((line (buffer-substring-no-properties (line-beginning-position) (line-end-position))))
               (when (or (null match)
                         (string-match-p match (or (org-get-heading t t t t) ""))
                         (string-match-p match (mapconcat (function identity) (org-get-tags nil t) " ")))
                 (princ (concat line "\n")))))
           (goto-char (line-end-position)))))
    (error (message "outline: %s" (error-message-string err)) (kill-emacs 1))))'
