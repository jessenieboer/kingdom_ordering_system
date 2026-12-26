#!/usr/bin/env bash
# List one domain's reviewable benefits for break-down-benefits, with its charter.
# Usage: review-benefits.sh FILE
# Prints the domain's charter.txt (beside FILE) when present:
#   == charter: PATH
#   <charter text>
# then the active, reviewable benefits of FILE, one tab-separated record each, in file order:
#   benefit<TAB>LEVEL<TAB>COOKIE-or--<TAB>TITLE<TAB>OUTLINE-PATH
# Excluded: headings with a todo state (TODO, DONE, ...), headings tagged reference or event
# (locally or by inheritance), [#C] headings, and headings under a [#C] ancestor.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -ne 1 ]]; then
  printf '%s\n' "Usage: review-benefits.sh FILE" >&2
  exit 2
fi
file=$1
require_readable_file "${file}"
require_emacs
charter="$(dirname "${file}")/charter.txt"
if [[ -f $charter ]]; then
  printf '== charter: %s\n' "${charter}"
  cat "${charter}"
  [[ -z $(tail -c 1 "${charter}") ]] || printf '\n'
fi
export KOS_REVIEW_FILE=${file}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let ((inhibit-message t))
        (find-file (getenv "KOS_REVIEW_FILE"))
        (org-mode)
        (org-with-wide-buffer
         (goto-char (point-min))
         (while (re-search-forward org-heading-regexp nil t)
           (org-back-to-heading t)
           (let* ((title (org-get-heading t t t t))
                  (level (org-current-level))
                  (cookie (kos-priority-cookie))
                  (todo (org-get-todo-state))
                  (under-c (save-excursion
                             (let (found)
                               (while (and (not found) (org-up-heading-safe))
                                 (when (equal (kos-priority-cookie) "C") (setq found t)))
                               found)))
                  (path (kos-outline-path title)))
             (when (and (not todo)
                        (kos-benefit-p)
                        (not (equal cookie "C"))
                        (not under-c))
               (princ (format "benefit\t%d\t%s\t%s\t%s\n"
                              level (if cookie (concat "[#" cookie "]") "--") title path))))
           (goto-char (line-end-position)))))
    (error (message "review-benefits: %s" (error-message-string err)) (kill-emacs 1))))'
