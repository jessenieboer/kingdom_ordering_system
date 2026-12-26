#!/usr/bin/env bash
# Query org files with org-ql: print each match's file, outline path, and subtree.
# Usage: query.sh [--headings-only] FILE-OR-DIR 'ORG-QL-QUERY'
# A directory is searched recursively for *.org files, skipping inbox/ unless DIR itself is inbox/ or inside it.
# --headings-only prints only each match's heading line instead of its whole subtree.
# Env: KOS_ELPA (default ~/.local/share/kingdom-emacs/elpa) holds the org-ql install.
# Requires: bash 4.4+, emacs with org-ql.
# Exit codes: 0 success, 1 missing path or org-ql load failure, 2 bad usage or unreadable query.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: query.sh [--headings-only] FILE-OR-DIR 'ORG-QL-QUERY'" >&2
  exit 2
}
headings_only=
args=()
for arg in "$@"; do
  case $arg in
    --headings-only) headings_only=1 ;;
    -h | --help) usage ;;
    *) args+=("$arg") ;;
  esac
done
set -- "${args[@]}"
[[ $# -eq 2 ]] || usage
path=$1 query=$2
[[ -e ${path} ]] || fail "No such file or directory: ${path}"
require_emacs
"${HOME}/.local/bin/kos-sync" ensure > /dev/null 2>&1 || true # restart the background sync after a computer restart
export KOS_QUERY_PATH=${path} KOS_QUERY=${query} KOS_QUERY_HEADINGS_ONLY=${headings_only}
export KOS_ELPA=${KOS_ELPA:-${HOME}/.local/share/kingdom-emacs/elpa}
emacs -Q --batch --load "${lib_dir}/elpa-common.el" --load "${lib_dir}/org-heading.el" --eval '(progn
  (kos-elpa-init)
  (kos-elpa-recompile-stale)
  (condition-case err
      (require (quote org-ql))
    (error
     (message "query: org-ql failed to load from %s: %s" (kos-elpa-dir) (error-message-string err))
     (kill-emacs 1)))
  (let* ((path (expand-file-name (getenv "KOS_QUERY_PATH")))
         (kos-under-inbox (let ((parts (split-string (directory-file-name path) "/" t)))
                            (member "inbox" parts)))
         (headings-only (not (string-empty-p (or (getenv "KOS_QUERY_HEADINGS_ONLY") ""))))
         (query (condition-case err
                    (car (read-from-string (getenv "KOS_QUERY")))
                  (error
                   (message "query: Cannot read query: %s" (error-message-string err))
                   (kill-emacs 2))))
         (files (if (file-directory-p path)
                    (seq-remove (lambda (f)
                                 (or (string-prefix-p ".#" (file-name-nondirectory f))
                                     (and (not kos-under-inbox)
                                          (let ((rel (file-relative-name f path)))
                                            (or (string-prefix-p "inbox/" rel)
                                                (string-match-p "/inbox/" rel))))))
                                (directory-files-recursively path "[.]org$"))
                  (list path))))
    (dolist (m (org-ql-select files query
                 :action (lambda ()
                           (list (buffer-file-name)
                                 (line-number-at-pos)
                                 (kos-outline-path)
                                 (if headings-only
                                     (buffer-substring-no-properties
                                      (line-beginning-position) (line-end-position))
                                   (buffer-substring-no-properties
                                    (point) (save-excursion (org-end-of-subtree t t) (point))))))))
      (princ (format "== %s:%d :: %s\n%s\n" (nth 0 m) (nth 1 m) (nth 2 m) (string-trim-right (nth 3 m)))))))'
