#!/usr/bin/env bash
# File one capture: tag it, refile it into a benefits file, and report what remains.
# Usage: file-capture.sh [CAPTURE-FILE] TITLE TARGET-FILE [--target-heading HEADING] [--tag TAG]...
# CAPTURE-FILE defaults to <kos-root>/inbox/captures.org, where <kos-root> is the nearest ancestor
# of TARGET-FILE that contains inbox/captures.org.
# Everything is checked before anything changes (capture and target exist, TITLE names exactly one
# capture, HEADING names exactly one heading in TARGET-FILE, every TAG is valid), so a failed run
# leaves both files as they were. The capture is then refiled (under HEADING, or at top level
# without it) and the tags are added to it in TARGET-FILE.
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
  [[ -d $(dirname -- "${target}") ]] || fail "No such directory for target: ${target}"
  find_kos_root "${target}"
  while [[ -n ${kos_root_found} && ! -f ${kos_root_found}/inbox/captures.org ]]; do
    parent=$(dirname -- "${kos_root_found}")
    kos_root_found=
    [[ ${parent} == / ]] || find_kos_root "${parent}"
  done
  [[ -n ${kos_root_found} ]] || fail "No default capture file above ${target}; pass CAPTURE-FILE"
  capture=${kos_root_found}/inbox/captures.org
fi
require_file "${capture}"
require_file "${target}"

tags_text=
for tag in "${tags[@]}"; do
  tags_text+="x${tag}"$'\n'
done

# Check everything, and give the capture a temporary unique ID unless it already has one.
export KOS_FC_CAPTURE=${capture} KOS_FC_TARGET=${target} KOS_FC_TITLE=${title}
export KOS_FC_THEAD=${target_heading} KOS_FC_TAGS=${tags_text}
marker=$(emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (require (quote org-id))
  (kos-batch-init)
  (condition-case err
      (let ((title (getenv "KOS_FC_TITLE"))
            (thead (or (getenv "KOS_FC_THEAD") ""))
            (raw-tags (mapcar (lambda (tag) (substring tag 1))
                              (split-string (or (getenv "KOS_FC_TAGS") "") "\n" t)))
            (inhibit-message t)
            id created)
        (mapcar (function kos-clean-tag) raw-tags)
        (with-current-buffer (find-file-noselect (getenv "KOS_FC_TARGET"))
          (unless (derived-mode-p (quote org-mode)) (org-mode))
          (unless (string-empty-p thead) (kos-find-heading thead)))
        (with-current-buffer (find-file-noselect (getenv "KOS_FC_CAPTURE"))
          (unless (derived-mode-p (quote org-mode)) (org-mode))
          (goto-char (kos-find-heading title))
          (org-back-to-heading t)
          (setq id (org-entry-get (point) "ID"))
          (unless id
            (setq id (org-id-new) created t)
            (org-entry-put (point) "ID" id)
            (save-buffer))
          (princ (concat id "\t" (if created "created" "existing") "\n"))))
    (error (message "file-capture: %s" (error-message-string err)) (kill-emacs 1))))')
IFS=$'\t' read -r marker_id marker_created <<< "${marker}"

# Remove the temporary ID from the capture again when the refile did not happen.
drop_marker() {
  [[ ${marker_created} == created ]] || return 0
  KOS_FC_ID=${marker_id} emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
    (require (quote org))
    (kos-batch-init)
    (with-current-buffer (find-file-noselect (getenv "KOS_FC_CAPTURE"))
      (org-mode)
      (org-with-wide-buffer
       (goto-char (point-min))
       (while (re-search-forward org-heading-regexp nil t)
         (org-back-to-heading t)
         (when (string-equal (org-entry-get (point) "ID") (getenv "KOS_FC_ID"))
           (org-entry-delete (point) "ID"))
         (goto-char (line-end-position))))
      (when (buffer-modified-p) (save-buffer))))' > /dev/null
}

if [[ -n ${target_heading} ]]; then
  refile_args=("${capture}" "${title}" "${target}" "${target_heading}")
else
  refile_args=("${capture}" "${title}" "${target}")
fi
if ! "${scripts_dir}/refile-heading.sh" "${refile_args[@]}" > /dev/null; then
  drop_marker
  exit 1
fi

drop_id=0
[[ ${marker_created} == created ]] && drop_id=1
export KOS_FC_ID=${marker_id} KOS_FC_DROP_ID=${drop_id}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --load "${lib_dir}/capture-common.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let* ((title (getenv "KOS_FC_TITLE"))
             (thead (or (getenv "KOS_FC_THEAD") ""))
             (id (getenv "KOS_FC_ID"))
             (raw-tags (mapcar (lambda (tag) (substring tag 1))
                               (split-string (or (getenv "KOS_FC_TAGS") "") "\n" t)))
             (inhibit-message t)
             (remaining (with-current-buffer (find-file-noselect (getenv "KOS_FC_CAPTURE"))
                          (org-mode) (length (kos-top-headings))))
             tags)
        (with-current-buffer (find-file-noselect (getenv "KOS_FC_TARGET"))
          (org-mode)
          (goto-char (point-min))
          (let (found)
            (org-with-wide-buffer
             (while (and (not found) (re-search-forward org-heading-regexp nil t))
               (org-back-to-heading t)
               (when (string-equal (org-entry-get (point) "ID") id)
                 (setq found (point)))
               (goto-char (line-end-position))))
            (unless found (error "Filed heading %s not found in %s" title (buffer-name)))
            (goto-char found))
          (dolist (tag (mapcar (function kos-clean-tag) raw-tags))
            (org-toggle-tag tag (quote on)))
          (when (string-equal (getenv "KOS_FC_DROP_ID") "1")
            (org-entry-delete (point) "ID"))
          (when (buffer-modified-p) (save-buffer))
          (setq tags (org-get-tags nil t)))
        (let ((only-ref-event (and tags (seq-every-p (lambda (tg) (member tg (quote ("reference" "event")))) tags))))
          (princ (format "filed\t%s\t%s\t%s\t%s\n" title (getenv "KOS_FC_TARGET")
                         (if (string-empty-p thead) "--" thead)
                         (if tags (mapconcat (function identity) tags ",") "--")))
          (princ (format "remaining=%d\n" remaining))
          (princ (format "notify_tactician=%s\n" (if only-ref-event "no" "yes")))))
    (error (message "file-capture: %s" (error-message-string err)) (kill-emacs 1))))'
