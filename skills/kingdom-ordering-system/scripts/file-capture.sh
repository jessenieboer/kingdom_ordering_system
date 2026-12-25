#!/usr/bin/env bash
# File one capture: tag it, refile it into a benefits file, and report what remains.
# Usage: file-capture.sh [CAPTURE-FILE] TITLE TARGET-FILE [--target-heading HEADING] [--tag TAG]...
# CAPTURE-FILE defaults to <kos-root>/inbox/captures.org, where <kos-root> is the nearest ancestor
# of TARGET-FILE that contains inbox/captures.org.
# Tags are applied to the capture before it is refiled (under HEADING, or at top level without it).
# Output:
#   filed<TAB>TITLE<TAB>TARGET-FILE<TAB>TARGET-HEADING-or--<TAB>TAGS-or--
#   remaining=<N>            top-level headings left in CAPTURE-FILE
#   notify_tactician=yes|no  no when the filed heading's tags are only reference and/or event
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file, no default capture file, or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"
scripts_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

usage() {
  printf '%s\n' "Usage: file-capture.sh [CAPTURE-FILE] TITLE TARGET-FILE [--target-heading HEADING] [--tag TAG]..." >&2
  exit 2
}
positional=() target_heading='' tags=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --target-heading)
      [[ $# -ge 2 ]] || usage
      [[ -z ${target_heading} ]] || fail_usage "--target-heading given twice"
      target_heading=$2; shift 2 ;;
    --tag)
      [[ $# -ge 2 ]] || usage
      [[ -n $2 ]] || fail_usage "--tag needs a tag"
      tags+=("$2"); shift 2 ;;
    -h | --help) usage ;;
    --*) fail_usage "Unknown option: $1" ;;
    *) positional+=("$1"); shift ;;
  esac
done
case ${#positional[@]} in
  2) capture='' title=${positional[0]} target=${positional[1]} ;;
  3) capture=${positional[0]} title=${positional[1]} target=${positional[2]} ;;
  *) usage ;;
esac
[[ -n ${title} ]] || fail_usage "Empty title"
require_emacs
if [[ -z ${capture} ]]; then
  d=$(cd "$(dirname "${target}")" 2>/dev/null && pwd -P) || fail "No such directory for target: ${target}"
  while [[ ${d} != / && ! -f ${d}/inbox/captures.org ]]; do d=$(dirname "${d}"); done
  [[ -f ${d}/inbox/captures.org ]] || fail "No default capture file above ${target}; pass CAPTURE-FILE"
  capture=${d}/inbox/captures.org
fi
require_file "${capture}"
require_file "${target}"

if [[ ${#tags[@]} -gt 0 ]]; then
  "${scripts_dir}/set-heading.sh" tag "${capture}" "${title}" "${tags[@]}" > /dev/null
fi
if [[ -n ${target_heading} ]]; then
  "${scripts_dir}/refile-heading.sh" "${capture}" "${title}" "${target}" "${target_heading}" > /dev/null
else
  "${scripts_dir}/refile-heading.sh" "${capture}" "${title}" "${target}" > /dev/null
fi

export KOS_FC_CAPTURE=${capture} KOS_FC_TARGET=${target} KOS_FC_TITLE=${title}
export KOS_FC_THEAD=${target_heading}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --load "${lib_dir}/capture-common.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let* ((title (getenv "KOS_FC_TITLE"))
             (thead (getenv "KOS_FC_THEAD"))
             (remaining (with-current-buffer (find-file-noselect (getenv "KOS_FC_CAPTURE"))
                          (org-mode) (length (kos-top-headings))))
             (tags (with-current-buffer (find-file-noselect (getenv "KOS_FC_TARGET"))
                     (org-mode)
                     (goto-char (kos-find-heading title))
                     (org-back-to-heading t)
                     (org-get-tags nil t)))
             (only-ref-event (and tags (seq-every-p (lambda (tg) (member tg (quote ("reference" "event")))) tags))))
        (princ (format "filed\t%s\t%s\t%s\t%s\n" title (getenv "KOS_FC_TARGET")
                       (if (string-empty-p thead) "--" thead)
                       (if tags (mapconcat (function identity) tags ",") "--")))
        (princ (format "remaining=%d\n" remaining))
        (princ (format "notify_tactician=%s\n" (if only-ref-event "no" "yes"))))
    (error (message "file-capture: %s" (error-message-string err)) (kill-emacs 1))))'
