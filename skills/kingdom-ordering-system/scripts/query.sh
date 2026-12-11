#!/usr/bin/env bash
# Query org files with org-ql: print each match's file, outline path, and subtree.
# Usage: query.sh FILE-OR-DIR 'ORG-QL-QUERY'
# A directory is searched recursively for *.org files. The query is an org-ql sexp, e.g. '(priority)'.
# Env: KOS_ELPA (default ~/.local/share/kingdom-emacs/elpa) holds the org-ql install.
# Requires: bash 4.4+, emacs with org-ql.
# Exit codes: 0 success, 1 missing path or org-ql load failure, 2 bad usage or unreadable query.
set -Eeuo pipefail
shopt -s inherit_errexit
if [[ $# -ne 2 ]]; then
  printf '%s\n' "Usage: query.sh FILE-OR-DIR 'ORG-QL-QUERY'" >&2
  exit 2
fi
path=$1
query=$2
if [[ ! -e ${path} ]]; then
  printf '%s\n' "No such file or directory: ${path}" >&2
  exit 1
fi
"${HOME}/.local/bin/kos-sync" ensure > /dev/null 2>&1 || true # restart the background sync after a computer restart
export KOS_QUERY_PATH=${path}
export KOS_QUERY=${query}
export KOS_ELPA=${KOS_ELPA:-${HOME}/.local/share/kingdom-emacs/elpa}
emacs -Q --batch --eval '(progn
  (setq backtrace-on-error-noninteractive nil)
  (require (quote package))
  (setq package-user-dir (getenv "KOS_ELPA"))
  (package-initialize)
  (condition-case err
      (require (quote org-ql))
    (error
     (message "org-ql failed to load from %s: %s" (getenv "KOS_ELPA") (error-message-string err))
     (kill-emacs 1)))
  (let* ((path (expand-file-name (getenv "KOS_QUERY_PATH")))
         (query (condition-case err
                    (car (read-from-string (getenv "KOS_QUERY")))
                  (error
                   (message "Cannot read query: %s" (error-message-string err))
                   (kill-emacs 2))))
         (files (if (file-directory-p path)
                    (seq-remove (lambda (f) (string-prefix-p ".#" (file-name-nondirectory f)))
                                (directory-files-recursively path "[.]org$"))
                  (list path))))
    (dolist (m (org-ql-select files query
                 :action (lambda ()
                           (list (buffer-file-name)
                                 (line-number-at-pos)
                                 (mapconcat (function identity)
                                            (append (org-get-outline-path) (list (org-get-heading t t t t)))
                                            " > ")
                                 (buffer-substring-no-properties
                                  (point) (save-excursion (org-end-of-subtree t t) (point)))))))
      (princ (format "== %s:%d :: %s\n%s\n" (nth 0 m) (nth 1 m) (nth 2 m) (string-trim-right (nth 3 m)))))))'
