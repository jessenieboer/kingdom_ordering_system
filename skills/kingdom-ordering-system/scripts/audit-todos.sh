#!/usr/bin/env bash
# Dependency and TODO-field audit of benefits files.
# Usage: audit-todos.sh FILE-OR-DIR [FILE-OR-DIR ...]
# A directory is searched recursively for *.org files, skipping inbox/, *_archive files,
# history.org, and hidden files and directories (such as .git/). Files named more than once
# are audited once, in argument order (directory contents sorted).
# With exactly one FILE argument, the output is unchanged from the single-file form.
# Otherwise, each audited file's records are preceded by a "file<TAB>PATH" line.
# Runs clean-dependencies.sh with the kos-root (nearest ancestor of FILE containing inbox/,
# else FILE's directory) and FILE, prints its records unchanged, then one record per open TODO:
#   todo<TAB>TITLE<TAB>OUTLINE-PATH<TAB>workers=<#tags-or--><TAB>contexts=<@tags-or--><TAB>dates=<...or--><TAB>deps=<ids-or-->[<TAB>missing: <fields>]
# Dates list SCHEDULED, DEADLINE, and active timestamps in the heading's own entry.
# missing lists worker, context, and/or date when absent.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -lt 1 ]]; then
  printf '%s\n' "Usage: audit-todos.sh FILE-OR-DIR [FILE-OR-DIR ...]" >&2
  exit 2
fi

single_file=
if [[ $# -eq 1 && -f $1 && ! -d $1 ]]; then
  single_file=1
fi

files=()
declare -A seen=()
add_file() {
  local abs
  abs=$(cd "$(dirname -- "$1")" && pwd -P)/$(basename -- "$1")
  if [[ -z ${seen[${abs}]+x} ]]; then
    seen[${abs}]=1
    files+=("${abs}")
  fi
}

# collect_audit_files DIR: like collect_org_files, but also skips history.org and hidden directories.
collect_audit_files() {
  local f
  org_files=()
  while IFS= read -r -d '' f; do
    org_files+=("${f}")
  done < <(find "$1" \( -mindepth 1 -type d -name '.*' -prune \) -o \
    \( -type f -name '*.org' ! -name '.*' ! -name '*_archive' ! -name 'history.org' ! -path '*/inbox/*' -print0 \) | sort -z)
}

for arg in "$@"; do
  if [[ -d ${arg} ]]; then
    collect_audit_files "${arg}"
    for f in "${org_files[@]}"; do
      add_file "${f}"
    done
  else
    require_readable_file "${arg}"
    add_file "${arg}"
  fi
done
require_emacs

audit_file() {
  local abs=$1 root
  find_kos_root "${abs}"
  root=${kos_root_found:-$(dirname "${abs}")}
  if [[ -z ${single_file} ]]; then
    printf 'file\t%s\n' "${abs}"
  fi
  "${scripts_dir}/clean-dependencies.sh" "${root}" "${abs}"

  export KOS_AUDIT_FILE=${abs}
  emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
    (require (quote org))
    (kos-batch-init)
    (condition-case err
        (progn
          (find-file (getenv "KOS_AUDIT_FILE"))
          (org-mode)
          (org-with-wide-buffer
           (goto-char (point-min))
           (while (re-search-forward org-heading-regexp nil t)
             (org-back-to-heading t)
             (when (string-equal (org-get-todo-state) "TODO")
               (let* ((title (org-get-heading t t t t))
                      (path (kos-outline-path title))
                      (tags (org-get-tags nil t))
                      (workers (seq-filter (lambda (tg) (string-prefix-p "#" tg)) tags))
                      (contexts (seq-filter (lambda (tg) (string-prefix-p "@" tg)) tags))
                      (dep (org-entry-get (point) "dependencies"))
                      (dates nil)
                      (end (save-excursion (org-end-of-meta-data t) (point)))
                      (entry-end (save-excursion
                                   (outline-next-heading)
                                   (point))))
                 (dolist (pair (quote (("SCHEDULED" . "scheduled") ("DEADLINE" . "deadline"))))
                   (let ((v (org-entry-get (point) (car pair))))
                     (when v (push (concat (cdr pair) " " v) dates))))
                 (save-excursion
                   (goto-char end)
                   (while (re-search-forward org-ts-regexp-both entry-end t)
                     (let ((ts (match-string-no-properties 0)))
                       (when (string-prefix-p "<" ts) (push (concat "timestamp " ts) dates)))))
                 (setq dates (nreverse dates))
                 (let ((missing nil))
                   (unless workers (push "worker" missing))
                   (unless contexts (push "context" missing))
                   (unless dates (push "date" missing))
                   (princ (format "todo\t%s\t%s\tworkers=%s\tcontexts=%s\tdates=%s\tdeps=%s"
                                  title path
                                  (if workers (mapconcat (function identity) workers ",") "--")
                                  (if contexts (mapconcat (function identity) contexts ",") "--")
                                  (if dates (mapconcat (function identity) dates "; ") "--")
                                  (if (kos-dependencies) dep "--")))
                   (when missing
                     (princ (format "\tmissing: %s" (mapconcat (function identity) (nreverse missing) ", "))))
                   (princ "\n"))))
             (goto-char (line-end-position)))))
      (error (message "audit-todos: %s" (error-message-string err)) (kill-emacs 1))))'
}

for f in "${files[@]}"; do
  audit_file "${f}"
done
