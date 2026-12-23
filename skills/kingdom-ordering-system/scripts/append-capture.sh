#!/usr/bin/env bash
# Append one or more captures to the capture file CAPTURE-FILE, creating it if it is missing.
# Usage: append-capture.sh CAPTURE-FILE HEADING SOURCE [--body TEXT | --body-file PATH]
#        append-capture.sh CAPTURE-FILE --batch JSONL-FILE
# Each capture is written as a top-level heading with a :SOURCE: property:
#   * HEADING
#   :PROPERTIES:
#   :SOURCE: SOURCE
#   :END:
#   BODY
# --body TEXT sets the body; a newline in TEXT starts a new body line. --body-file PATH reads the
# body from PATH.
# --batch JSONL-FILE appends one capture per non-empty line of JSONL-FILE ("-" reads standard input).
# Each line is a JSON object with the strings "heading" and "source", and optionally "body".
# HEADING and SOURCE cannot be empty or only whitespace, or contain a newline or carriage return.
# In a body, a line that Org would read as a heading (stars followed by a space) or that is only
# stars gets a leading comma, Org's own escape, so it stays body text.
# The current contents of CAPTURE-FILE are copied to a temporary file beside it, the new captures
# are appended there, and Emacs in Org mode checks the result: every existing heading is unchanged,
# and each new heading is level 1 with the given title and its own :SOURCE: drawer. Only a checked
# file is moved over CAPTURE-FILE, so a failed run leaves CAPTURE-FILE unchanged.
# Prints "appended 1 capture to CAPTURE-FILE" or "appended N captures to CAPTURE-FILE".
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 unreadable input, unwritable directory, or failed validation, 2 bad usage or invalid heading, source, or JSONL.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: append-capture.sh CAPTURE-FILE HEADING SOURCE [--body TEXT | --body-file PATH]" \
    "       append-capture.sh CAPTURE-FILE --batch JSONL-FILE" >&2
  exit 2
}
fail_usage() {
  printf '%s\n' "append-capture: $1" >&2
  exit 2
}
fail() {
  printf '%s\n' "append-capture: $1" >&2
  exit 1
}

if [[ $# -lt 2 ]]; then
  usage
fi
file=$1
shift
heading=
source_name=
body=
body_file=
has_body=
has_body_file=
batch=
jsonl=
if [[ $1 == "--batch" ]]; then
  [[ $# -eq 2 ]] || usage
  batch=1
  jsonl=$2
else
  [[ $# -ge 2 ]] || usage
  heading=$1
  source_name=$2
  shift 2
  while [[ $# -gt 0 ]]; do
    case $1 in
      --body | --body-file)
        [[ $# -ge 2 ]] || usage
        case $1 in
          --body) [[ -z ${has_body} ]] || usage; has_body=1; body=$2 ;;
          --body-file) [[ -z ${has_body_file} ]] || usage; has_body_file=1; body_file=$2 ;;
        esac
        shift 2
        ;;
      *) usage ;;
    esac
  done
  [[ -z ${has_body} || -z ${has_body_file} ]] || usage
fi

command -v emacs > /dev/null 2>&1 || fail "emacs is not installed"
if [[ -e ${file} && ! -f ${file} ]]; then
  fail "Not a regular file: ${file}"
fi
if [[ -f ${file} && ! -r ${file} ]]; then
  fail "Cannot read: ${file}"
fi
dir=$(dirname -- "${file}")
if [[ ! -d ${dir} ]]; then
  fail "No such directory: ${dir}"
fi
if [[ ! -w ${dir} ]]; then
  fail "Cannot write in directory: ${dir}"
fi

work=$(mktemp -d)
staged=
cleanup() {
  rm -rf -- "${work}"
  if [[ -n ${staged} ]]; then rm -f -- "${staged}"; fi
}
trap cleanup EXIT

if [[ -n ${batch} ]]; then
  mode="batch"
  if [[ ${jsonl} == "-" ]]; then
    input=${work}/batch.jsonl
    cat > "${input}"
  else
    input=${jsonl}
    [[ -f ${input} && -r ${input} ]] || fail "Cannot read JSONL file: ${input}"
  fi
  body_path=
else
  mode="single"
  input=
  check_field() {
    local name=$1 value=$2
    if [[ ! ${value} =~ [^[:space:]] ]]; then
      fail_usage "${name} is empty"
    fi
    if [[ ${value} == *$'\n'* || ${value} == *$'\r'* ]]; then
      fail_usage "${name} contains a line break"
    fi
  }
  check_field HEADING "${heading}"
  check_field SOURCE "${source_name}"
  body_path=${work}/body
  : > "${body_path}"
  if [[ -n ${has_body} ]]; then
    printf '%s' "${body}" > "${body_path}"
  elif [[ -n ${has_body_file} ]]; then
    [[ -f ${body_file} && -r ${body_file} ]] || fail "Cannot read body file: ${body_file}"
    cat -- "${body_file}" > "${body_path}"
  fi
fi

staged=$(mktemp -- "${dir}/.$(basename -- "${file}").append.XXXXXX")
if [[ -f ${file} ]]; then
  cat -- "${file}" > "${staged}"
  chmod "$(stat -c '%a' -- "${file}")" -- "${staged}"
else
  chmod 644 -- "${staged}"
fi
count_file=${work}/count
export KOS_CAPTURE_FILE=${file}
export KOS_CAPTURE_STAGED=${staged}
export KOS_CAPTURE_MODE=${mode}
export KOS_CAPTURE_INPUT=${input}
export KOS_CAPTURE_HEADING=${heading}
export KOS_CAPTURE_SOURCE=${source_name}
export KOS_CAPTURE_BODY=${body_path}
export KOS_CAPTURE_COUNT=${count_file}
status=0
emacs -Q --batch --eval '(progn
  (require (quote org))
  (setq make-backup-files nil backtrace-on-error-noninteractive nil)
  (defun kos-env (name) (or (getenv name) ""))
  (defun kos-read-bytes (path)
    (decode-coding-string
     (with-temp-buffer
       (set-buffer-multibyte nil)
       (insert-file-contents-literally path)
       (buffer-string))
     (quote utf-8)))
  (defun kos-blank-p (s) (string-match-p (rx bos (* space) eos) s))
  (defun kos-break-p (s) (string-match-p (rx (any "\n\r")) s))
  (defun kos-headings ()
    "Return (LEVEL TITLE SOURCE DRAWER-OK) for each heading in the buffer."
    (let (result)
      (org-with-wide-buffer
       (goto-char (point-min))
       (while (re-search-forward org-heading-regexp nil t)
         (org-back-to-heading t)
         (let* ((level (org-current-level))
                (title (org-get-heading t t t t))
                (start (line-beginning-position 2))
                (end (save-excursion (org-end-of-subtree t t) (point)))
                (lines (split-string (buffer-substring-no-properties start end) "\n"))
                (drawer (and (>= (length lines) 3)
                             (string-match-p (rx "PROPERTIES:") (string-trim (nth 0 lines)))
                             (string-equal (string-trim (nth 0 lines)) ":PROPERTIES:")
                             (string-prefix-p ":SOURCE: " (nth 1 lines))
                             (string-equal (string-trim (nth 2 lines)) ":END:"))))
           (push (list level title (org-entry-get (point) "SOURCE") drawer) result)
           (goto-char (line-end-position)))))
      (nreverse result)))
  (defun kos-escape-body (body)
    "Drop trailing newlines from BODY and comma-escape lines Org would read as headings."
    (let ((lines (split-string (replace-regexp-in-string (rx (+ (any "\n\r")) eos) "" body) "\n")))
      (mapconcat (lambda (line)
                   (let ((bare (if (string-suffix-p "\r" line) (substring line 0 -1) line)))
                     (if (or (string-match-p (rx bos (+ "*") space) bare)
                             (string-match-p (rx bos (+ "*") eos) bare))
                         (concat "," line)
                       line)))
                 lines "\n")))
  (defun kos-batch-items (path)
    (let ((n 0) items)
      (dolist (line (split-string (kos-read-bytes path) "\n"))
        (setq n (1+ n))
        (unless (kos-blank-p line)
          (let ((obj (condition-case nil
                         (json-parse-string line :object-type (quote alist))
                       (error (progn (message "append-capture: %s: line %d: invalid JSON" path n)
                                     (kill-emacs 2))))))
            (unless (listp obj)
              (message "append-capture: %s: line %d: not a JSON object" path n)
              (kill-emacs 2))
            (dolist (key (quote (heading source)))
              (let ((cell (assq key obj)))
                (cond
                 ((null cell)
                  (message "append-capture: %s: line %d: missing \"%s\"" path n key)
                  (kill-emacs 2))
                 ((not (stringp (cdr cell)))
                  (message "append-capture: %s: line %d: \"%s\" is not a string" path n key)
                  (kill-emacs 2))
                 ((kos-blank-p (cdr cell))
                  (message "append-capture: %s: line %d: \"%s\" is empty" path n key)
                  (kill-emacs 2))
                 ((kos-break-p (cdr cell))
                  (message "append-capture: %s: line %d: \"%s\" contains a line break" path n key)
                  (kill-emacs 2)))))
            (let ((b (assq (quote body) obj)))
              (when (and b (not (null (cdr b))) (not (eq (cdr b) :null)) (not (stringp (cdr b))))
                (message "append-capture: %s: line %d: \"body\" is not a string" path n)
                (kill-emacs 2))
              (push (list (cdr (assq (quote heading) obj))
                          (cdr (assq (quote source) obj))
                          (if (and b (stringp (cdr b))) (cdr b) ""))
                    items)))))
      (nreverse items)))
  (condition-case err
      (let* ((file (getenv "KOS_CAPTURE_FILE"))
             (staged (getenv "KOS_CAPTURE_STAGED"))
             (items (if (string-equal (kos-env "KOS_CAPTURE_MODE") "batch")
                        (kos-batch-items (kos-env "KOS_CAPTURE_INPUT"))
                      (list (list (kos-env "KOS_CAPTURE_HEADING")
                                  (kos-env "KOS_CAPTURE_SOURCE")
                                  (kos-read-bytes (kos-env "KOS_CAPTURE_BODY"))))))
             (inhibit-message t)
             (coding-system-for-write (quote utf-8-unix))
             before after)
        (write-region (number-to-string (length items)) nil (getenv "KOS_CAPTURE_COUNT") nil (quote silent))
        (when items
          (with-temp-buffer
            (set-buffer-multibyte nil)
            (insert-file-contents-literally staged)
            (set-buffer-multibyte t)
            (decode-coding-region (point-min) (point-max) (quote utf-8))
            (org-mode)
            (setq before (kos-headings))
            (goto-char (point-max))
            (unless (or (bobp) (bolp)) (insert "\n"))
            (unless (or (bobp)
                        (save-excursion (forward-line -1) (looking-at-p (rx (* blank) eol))))
              (insert "\n"))
            (dolist (item items)
              (let ((heading (nth 0 item))
                    (source (nth 1 item))
                    (body (kos-escape-body (nth 2 item)))
                    (start (point)))
                (insert "* " heading "\n")
                (goto-char start)
                (unless (and (= (org-current-level) 1)
                             (string-equal (org-get-heading t t t t) heading))
                  (error "HEADING cannot be stored as a heading title: %s" heading))
                (goto-char (line-beginning-position 2))
                (insert ":PROPERTIES:\n:SOURCE: " source "\n:END:\n")
                (unless (string-empty-p body) (insert body "\n"))
                (insert "\n")))
            (let ((coding-system-for-write (quote utf-8-unix)))
              (write-region (point-min) (point-max) staged nil (quote silent)))
            (setq after (kos-headings)))
          (with-temp-buffer
            (insert-file-contents staged)
            (org-mode)
            (let ((reread (kos-headings))
                  (new nil))
              (unless (equal reread after)
                (error "Staged file does not read back as written"))
              (unless (and (>= (length after) (length before))
                           (equal before (butlast after (- (length after) (length before)))))
                (error "Existing headings in %s would change" file))
              (setq new (nthcdr (length before) after))
              (unless (= (length new) (length items))
                (error "Expected %d new headings, found %d" (length items) (length new)))
              (let ((rest items))
                (dolist (h new)
                  (let ((heading (nth 0 (car rest)))
                        (source (nth 1 (car rest))))
                    (unless (and (= (nth 0 h) 1) (string-equal (nth 1 h) heading))
                      (error "New heading did not parse as expected: %s" heading))
                    (unless (nth 3 h)
                      (error "Properties drawer of %s is not directly below its heading" heading))
                    (unless (string-equal (or (nth 2 h) "") source)
                      (error "SOURCE of %s did not parse as given: %s" heading source)))
                  (setq rest (cdr rest))))))))
    (error (message "append-capture: %s" (error-message-string err)) (kill-emacs 1))))' || status=$?
if [[ ${status} -ne 0 ]]; then
  if [[ ${status} -eq 2 ]]; then exit 2; fi
  exit 1
fi

count=$(cat "${count_file}")
if [[ ${count} -eq 0 ]]; then
  printf '%s\n' "appended 0 captures to ${file}"
  exit 0
fi
mv -f -- "${staged}" "${file}"
staged=
if [[ ${count} -eq 1 ]]; then
  printf '%s\n' "appended 1 capture to ${file}"
else
  printf '%s\n' "appended ${count} captures to ${file}"
fi
