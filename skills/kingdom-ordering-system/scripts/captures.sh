#!/usr/bin/env bash
# List, append, and batch-apply capture actions on CAPTURE-FILE.
# Usage: captures.sh list CAPTURE-FILE [--from N] [--limit M] [--preview-chars K]
#        captures.sh append CAPTURE-FILE HEADING SOURCE [--body TEXT | --body-file PATH]
#        captures.sh append CAPTURE-FILE --batch JSONL-FILE
#        captures.sh apply CAPTURE-FILE PLAN-JSONL [--dry-run]
# Subcommands:
#   list    print a compact numbered TSV table (INDEX LINE TITLE SOURCE PREVIEW [DUPLICATE]) plus footer.
#   append  add one capture or a JSONL batch ("-" reads stdin) as top-level headings with :SOURCE:,
#           comma-escaping heading-like body lines; verified with Emacs before replacing CAPTURE-FILE.
#   apply   apply a JSONL batch of actions (archive, refile, inline_note, skip; "-" reads stdin) in one
#           all-or-nothing Emacs-checked pass. Checks duplicate titles and preserves COMMENT on refile
#           with new_title. --dry-run runs all checks and prints the summary without modifying files.
# Requires: bash 4.4+, emacs (and GNU date for apply with dates).
# Exit codes: 0 success, 1 missing/unreadable/unwritable file or failed check, 2 bad usage or invalid input.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' \
    "Usage: captures.sh list CAPTURE-FILE [--from N] [--limit M] [--preview-chars K]" \
    "       captures.sh append CAPTURE-FILE HEADING SOURCE [--body TEXT | --body-file PATH]" \
    "       captures.sh append CAPTURE-FILE --batch JSONL-FILE" \
    "       captures.sh apply CAPTURE-FILE PLAN-JSONL [--dry-run]" >&2
  exit 2
}

[[ $# -ge 1 ]] || usage
sub=$1
shift
require_emacs

case "${sub}" in
  list)
    [[ $# -ge 1 ]] || usage
    case $1 in -h | --help) usage ;; esac
    file=$1
    shift
    from=1 limit='' preview=120
    seen_from='' seen_limit='' seen_preview=''
    is_uint() { [[ $1 =~ ^(0|[1-9][0-9]*)$ && ${#1} -le 9 ]]; }
    while [[ $# -gt 0 ]]; do
      case $1 in
        --from | --limit | --preview-chars)
          [[ $# -ge 2 ]] || usage
          case $1 in
            --from)
              [[ -z ${seen_from} ]] || usage; seen_from=1
              is_uint "$2" && [[ $2 -ge 1 ]] || fail_usage "--from needs a positive integer: $2"
              from=$2 ;;
            --limit)
              [[ -z ${seen_limit} ]] || usage; seen_limit=1
              is_uint "$2" || fail_usage "--limit needs a non-negative integer: $2"
              limit=$2 ;;
            --preview-chars)
              [[ -z ${seen_preview} ]] || usage; seen_preview=1
              is_uint "$2" || fail_usage "--preview-chars needs a non-negative integer: $2"
              preview=$2 ;;
          esac
          shift 2 ;;
        *) usage ;;
      esac
    done
    require_readable_file "${file}"
    export KOS_LIST_FILE=${file} KOS_LIST_FROM=${from} KOS_LIST_LIMIT=${limit} KOS_LIST_PREVIEW=${preview}
    export LC_ALL=${LC_ALL:-C.UTF-8}
    emacs -Q --batch --load "${lib_dir}/org-heading.el" --load "${lib_dir}/capture-common.el" --eval '(progn
      (require (quote org))
      (kos-batch-init)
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
              (dolist (h (kos-top-headings))
                (goto-char (nth 3 h))
                (let* ((source (or (org-entry-get (point) "SOURCE") ""))
                       (bounds (kos-own-body-bounds))
                       (end (save-excursion (org-end-of-subtree t t) (point)))
                       (body (if (< (car bounds) end)
                                 (buffer-substring-no-properties (car bounds) end)
                               "")))
                  (push (list (nth 1 h) (nth 2 h) source
                              (string-trim (replace-regexp-in-string "[[:space:]]+" " " body)))
                        items))))
            (setq items (nreverse items))
            (dolist (it items)
              (let ((cell (assoc (nth 1 it) counts)))
                (if cell (setcdr cell (1+ (cdr cell))) (push (cons (nth 1 it) 1) counts))))
            (setq counts (nreverse counts))
            (let* ((total (length items))
                   (start (min from (1+ total)))
                   (stop (if limit (min total (+ start limit -1)) total))
                   (i 0) (shown 0))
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
        (error (message "captures list: %s" (error-message-string err)) (kill-emacs 1))))'
    ;;

  append)
    [[ $# -ge 2 ]] || usage
    file=$1
    shift
    heading='' source_name='' body='' body_file=''
    has_body='' has_body_file='' batch='' jsonl=''
    if [[ $1 == "--batch" ]]; then
      [[ $# -eq 2 ]] || usage
      batch=1 jsonl=$2
    else
      [[ $# -ge 2 ]] || usage
      heading=$1 source_name=$2
      shift 2
      while [[ $# -gt 0 ]]; do
        case $1 in
          --body | --body-file)
            [[ $# -ge 2 ]] || usage
            case $1 in
              --body) [[ -z ${has_body} ]] || usage; has_body=1; body=$2 ;;
              --body-file) [[ -z ${has_body_file} ]] || usage; has_body_file=1; body_file=$2 ;;
            esac
            shift 2 ;;
          *) usage ;;
        esac
      done
      [[ -z ${has_body} || -z ${has_body_file} ]] || usage
    fi
    [[ ! -e ${file} || -f ${file} ]] || fail "Not a regular file: ${file}"
    [[ ! -f ${file} || -r ${file} ]] || fail "Cannot read: ${file}"
    dir=$(dirname -- "${file}")
    [[ -d ${dir} ]] || fail "No such directory: ${dir}"
    [[ -w ${dir} ]] || fail "Cannot write in directory: ${dir}"
    work=$(mktemp -d)
    staged=
    # shellcheck disable=SC2329 # invoked by EXIT trap
    cleanup() {
      rm -rf -- "${work}"
      if [[ -n ${staged} ]]; then rm -f -- "${staged}"; fi
    }
    trap cleanup EXIT
    if [[ -n ${batch} ]]; then
      mode='batch'
      if [[ ${jsonl} == "-" ]]; then
        input=${work}/batch.jsonl
        cat > "${input}"
      else
        input=${jsonl}
        [[ -f ${input} && -r ${input} ]] || fail "Cannot read JSONL file: ${input}"
      fi
      body_path=
    else
      mode=single
      input=
      check_field() {
        local name=$1 value=$2
        [[ ${value} =~ [^[:space:]] ]] || fail_usage "${name} is empty"
        [[ ${value} != *$'\n'* && ${value} != *$'\r'* ]] || fail_usage "${name} contains a line break"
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
    export KOS_CAPTURE_FILE=${file} KOS_CAPTURE_STAGED=${staged} KOS_CAPTURE_MODE=${mode}
    export KOS_CAPTURE_INPUT=${input} KOS_CAPTURE_HEADING=${heading} KOS_CAPTURE_SOURCE=${source_name}
    export KOS_CAPTURE_BODY=${body_path} KOS_CAPTURE_COUNT=${count_file}
    status=0
    emacs -Q --batch --load "${lib_dir}/capture-common.el" --eval '(progn
      (require (quote org))
      (setq make-backup-files nil backtrace-on-error-noninteractive nil)
      (defun kos-env (name) (or (getenv name) ""))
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
                           (error (progn (message "captures append: %s: line %d: invalid JSON" path n)
                                         (kill-emacs 2))))))
                (unless (listp obj)
                  (message "captures append: %s: line %d: not a JSON object" path n)
                  (kill-emacs 2))
                (dolist (key (quote (heading source)))
                  (let ((cell (assq key obj)))
                    (cond
                     ((null cell)
                      (message "captures append: %s: line %d: missing \"%s\"" path n key)
                      (kill-emacs 2))
                     ((not (stringp (cdr cell)))
                      (message "captures append: %s: line %d: \"%s\" is not a string" path n key)
                      (kill-emacs 2))
                     ((kos-blank-p (cdr cell))
                      (message "captures append: %s: line %d: \"%s\" is empty" path n key)
                      (kill-emacs 2))
                     ((kos-break-p (cdr cell))
                      (message "captures append: %s: line %d: \"%s\" contains a line break" path n key)
                      (kill-emacs 2)))))
                (let ((b (assq (quote body) obj)))
                  (when (and b (not (null (cdr b))) (not (eq (cdr b) :null)) (not (stringp (cdr b))))
                    (message "captures append: %s: line %d: \"body\" is not a string" path n)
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
        (error (message "captures append: %s" (error-message-string err)) (kill-emacs 1))))' || status=$?
    if [[ ${status} -ne 0 ]]; then
      [[ ${status} -eq 2 ]] && exit 2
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
    ;;

  apply)
    [[ $# -ge 2 && $# -le 3 ]] || usage
    file=$1 plan=$2 dry=
    if [[ $# -eq 3 ]]; then
      [[ $3 == "--dry-run" ]] || usage
      dry=1
    fi
    require_readable_file "${file}"
    work=$(mktemp -d)
    declare -a staged_temps=() backups=()
    committed=
    # shellcheck disable=SC2329 # invoked by EXIT trap
    cleanup() {
      rm -rf -- "${work}"
      local t
      for t in "${staged_temps[@]}" "${backups[@]}"; do
        if [[ -n ${t} ]]; then rm -f -- "${t}"; fi
      done
      : "${committed}"
    }
    trap cleanup EXIT
    if [[ ${plan} == "-" ]]; then
      cat > "${work}/plan.jsonl"
    elif [[ -f ${plan} && -r ${plan} ]]; then
      cat -- "${plan}" > "${work}/plan.jsonl"
    else
      fail "Cannot read plan file: ${plan}"
    fi
    export KOS_PLAN_FILE=${file} KOS_PLAN_JSONL=${work}/plan.jsonl KOS_PLAN_WORK=${work}
    export LC_ALL=${LC_ALL:-C.UTF-8}
    status=0
    emacs -Q --batch \
      --load "${lib_dir}/org-heading.el" \
      --load "${lib_dir}/org-date.el" \
      --load "${lib_dir}/capture-common.el" \
      --load "${lib_dir}/apply-capture-plan.el" \
      > /dev/null 2> "${work}/emacs.err" || status=$?
    if [[ ${status} -ne 0 ]]; then
      grep -v '^Loading \|^Source file .* newer than byte-compiled file' "${work}/emacs.err" >&2 || true
      [[ ${status} -eq 2 ]] && exit 2
      exit 1
    fi
    [[ -f ${work}/manifest && -f ${work}/summary ]] || fail "engine produced no result"
    declare -a dests=() exists=() staged=()
    while IFS=$'\t' read -r src dest existed; do
      [[ -n ${dest} ]] || continue
      dir=$(dirname -- "${dest}")
      [[ -d ${dir} && -w ${dir} ]] || fail "Cannot write in directory: ${dir}"
      [[ ${existed} != 1 || -w ${dest} ]] || fail "Cannot write: ${dest}"
      tmp=$(mktemp -- "${dir}/.$(basename -- "${dest}").apply.XXXXXX")
      staged_temps+=("${tmp}")
      cat -- "${src}" > "${tmp}"
      if [[ ${existed} == 1 ]]; then
        chmod "$(stat -c '%a' -- "${dest}")" -- "${tmp}"
      else
        chmod 644 -- "${tmp}"
      fi
      dests+=("${dest}")
      exists+=("${existed}")
      staged+=("${tmp}")
    done < "${work}/manifest"
    print_summary() {
      [[ -z ${dry} ]] || printf '%s\n' "dry-run: yes"
      cat "${work}/summary"
      local list='' t
      for t in "${dests[@]}"; do
        if [[ -z ${list} ]]; then list=${t}; else list="${list}, ${t}"; fi
      done
      printf 'touched: %s\n' "${list:-none}"
    }
    if [[ -n ${dry} || ${#dests[@]} -eq 0 ]]; then
      print_summary
      exit 0
    fi
    restore() {
      local i
      for i in "${!dests[@]}"; do
        if [[ -n ${backups[i]:-} ]]; then
          mv -f -- "${backups[i]}" "${dests[i]}" || true
          backups[i]=
        elif [[ ${exists[i]} == 0 ]]; then
          rm -f -- "${dests[i]}"
        fi
      done
    }
    for i in "${!dests[@]}"; do
      if [[ ${exists[i]} == 1 ]]; then
        b=$(mktemp -- "$(dirname -- "${dests[i]}")/.$(basename -- "${dests[i]}").bak.XXXXXX")
        backups+=("${b}")
        cp -p -- "${dests[i]}" "${b}"
      else
        backups+=("")
      fi
    done
    ok=1
    for i in "${!dests[@]}"; do
      if ! mv -f -- "${staged[i]}" "${dests[i]}"; then ok=; break; fi
      staged_temps[i]=
    done
    if [[ -z ${ok} ]]; then
      restore
      fail "Could not replace every file; restored the originals"
    fi
    committed=1
    print_summary
    ;;

  *) usage ;;
esac
