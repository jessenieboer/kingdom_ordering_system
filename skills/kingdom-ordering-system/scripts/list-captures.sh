#!/usr/bin/env bash
# List the top-level captures in CAPTURE-FILE as a compact, numbered list.
# Usage: list-captures.sh CAPTURE-FILE [--from N] [--limit M] [--preview-chars K]
# One line per top-level heading, tab-separated:
#   INDEX  LINE  TITLE  SOURCE  PREVIEW  [DUPLICATE]
# INDEX is the 1-based position among top-level headings (the index apply-capture-plan.sh takes),
# LINE is the heading's 1-based start line, TITLE is the heading text without stars, todo state,
# priority cookie, or tags, SOURCE is the :SOURCE: property (empty if none), and PREVIEW is the
# capture's body and children on one line with whitespace collapsed, cut to K characters
# (K-1 characters followed by "…" when longer). [DUPLICATE] is added when 2+ top-level headings
# share the title. Tabs, newlines, and backslashes inside a field are written as \t, \n, and \\.
# The last line is a footer:
#   # captures: TOTAL  shown: FIRST-LAST  duplicate titles: D (TITLE, ...)
# shown is FIRST-LAST for the listed range, or "none" when nothing is listed.
# --from N starts at index N (default 1), --limit M lists at most M captures (default all),
# --preview-chars K sets the preview length (default 120, 0 for no preview).
# An empty capture file, or one with no top-level headings, prints only the footer.
# Reads CAPTURE-FILE only; nothing is written.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing or unreadable file or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: list-captures.sh CAPTURE-FILE [--from N] [--limit M] [--preview-chars K]" >&2
  exit 2
}
fail() {
  printf '%s\n' "list-captures: $1" >&2
  exit "${2:-1}"
}

[[ $# -ge 1 ]] || usage
case $1 in
  -h | --help) usage ;;
esac
file=$1
shift
from=1
limit=
preview=120
seen_from=
seen_limit=
seen_preview=
is_uint() { [[ $1 =~ ^(0|[1-9][0-9]*)$ && ${#1} -le 9 ]]; }
while [[ $# -gt 0 ]]; do
  case $1 in
    --from | --limit | --preview-chars)
      [[ $# -ge 2 ]] || usage
      case $1 in
        --from)
          [[ -z ${seen_from} ]] || usage
          seen_from=1
          is_uint "$2" && [[ $2 -ge 1 ]] || fail "--from needs a positive integer: $2" 2
          from=$2
          ;;
        --limit)
          [[ -z ${seen_limit} ]] || usage
          seen_limit=1
          is_uint "$2" || fail "--limit needs a non-negative integer: $2" 2
          limit=$2
          ;;
        --preview-chars)
          [[ -z ${seen_preview} ]] || usage
          seen_preview=1
          is_uint "$2" || fail "--preview-chars needs a non-negative integer: $2" 2
          preview=$2
          ;;
      esac
      shift 2
      ;;
    *) usage ;;
  esac
done

command -v emacs > /dev/null 2>&1 || fail "emacs is not installed"
[[ -f ${file} ]] || fail "No such file: ${file}"
[[ -r ${file} ]] || fail "Cannot read: ${file}"

export KOS_LIST_FILE=${file}
export KOS_LIST_FROM=${from}
export KOS_LIST_LIMIT=${limit}
export KOS_LIST_PREVIEW=${preview}
export LC_ALL=${LC_ALL:-C.UTF-8}
emacs -Q --batch --eval '(progn
  (require (quote org))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil org-id-track-globally nil)
  (defun kos-escape (s)
    (replace-regexp-in-string (rx (any "\t\n\\"))
      (lambda (m) (concat "\\" (cond ((string-equal m "\t") "t") ((string-equal m "\n") "n") (t "\\"))))
      (or s "") t t))
  (defun kos-cut (s k)
    (cond ((<= (length s) k) s)
          ((= k 0) "")
          (t (concat (substring s 0 (1- k)) "…"))))
  (condition-case err
      (let* ((file (getenv "KOS_LIST_FILE"))
             (from (string-to-number (getenv "KOS_LIST_FROM")))
             (limit-s (or (getenv "KOS_LIST_LIMIT") ""))
             (limit (unless (string-empty-p limit-s) (string-to-number limit-s)))
             (k (string-to-number (getenv "KOS_LIST_PREVIEW")))
             (coding-system-for-read (quote utf-8))
             items counts)
        (with-temp-buffer
          (insert-file-contents file)
          (org-mode)
          (org-with-wide-buffer
           (goto-char (point-min))
           (while (re-search-forward org-heading-regexp nil t)
             (org-back-to-heading t)
             (when (= (org-current-level) 1)
               (let* ((line (line-number-at-pos))
                      (title (org-get-heading t t t t))
                      (source (or (org-entry-get (point) "SOURCE") ""))
                      (end (save-excursion (org-end-of-subtree t t) (point)))
                      (body-start (save-excursion (org-end-of-meta-data t) (point)))
                      (body (if (< body-start end)
                                (buffer-substring-no-properties body-start end)
                              "")))
                 (push (list line title source
                             (string-trim (replace-regexp-in-string "[[:space:]]+" " " body)))
                       items)))
             (goto-char (line-end-position)))))
        (setq items (nreverse items))
        (dolist (it items)
          (let ((cell (assoc (nth 1 it) counts)))
            (if cell (setcdr cell (1+ (cdr cell))) (push (cons (nth 1 it) 1) counts))))
        (setq counts (nreverse counts))
        (let* ((total (length items))
               (start (min from (1+ total)))
               (stop (if limit (min total (+ start limit -1)) total))
               (i 0)
               (shown 0))
          (dolist (it items)
            (setq i (1+ i))
            (when (and (>= i start) (<= i stop))
              (setq shown (1+ shown))
              (princ (mapconcat (function kos-escape)
                                (list (number-to-string i)
                                      (number-to-string (nth 0 it))
                                      (nth 1 it)
                                      (nth 2 it)
                                      (kos-cut (nth 3 it) k))
                                "\t"))
              (when (> (cdr (assoc (nth 1 it) counts)) 1) (princ "\t[DUPLICATE]"))
              (princ "\n")))
          (let ((dups (delq nil (mapcar (lambda (c) (and (> (cdr c) 1) (kos-escape (car c)))) counts))))
            (princ (format "# captures: %d  shown: %s  duplicate titles: %d%s\n"
                           total
                           (if (> shown 0) (format "%d-%d" start (+ start shown -1)) "none")
                           (length dups)
                           (if dups (concat " (" (mapconcat (function identity) dups ", ") ")") ""))))))
    (error (message "list-captures: %s" (error-message-string err)) (kill-emacs 1))))'
