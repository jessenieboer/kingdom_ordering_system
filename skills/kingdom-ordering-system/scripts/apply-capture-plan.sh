#!/usr/bin/env bash
# Apply a decided plan of capture actions to CAPTURE-FILE in one all-or-nothing batch.
# Usage: apply-capture-plan.sh CAPTURE-FILE PLAN-JSONL [--dry-run]
# PLAN-JSONL "-" reads the plan from standard input.
# Each non-empty line of the plan is a JSON object naming one top-level capture and one action:
#   addressing: "index" (1-based position among top-level headings, as listed by list-captures.sh)
#               and/or "line" (1-based start line of the heading); at least one is required, and
#               when both are given they must name the same capture.
#               optional "title": the capture's heading title (without stars, todo state, priority
#               cookie, or tags); a mismatch aborts the run, which catches stale plans.
#   "action": "archive" | "refile" | "inline_note" | "skip"
#   archive:     move the capture subtree into its archive file (CAPTURE-FILE_archive), as
#                archive-heading.sh does.
#   refile:      move the capture subtree into "target_file"; as the last child of
#                "target_heading", or at the end of the top level when "target_heading" is
#                omitted, null, or empty. The capture's priority cookie is cleared unless
#                "keep_priority": true. Optional "new_title" renames it, optional "tags" (array of
#                strings) adds tags, optional "date" object sets a date as set-date.sh does:
#                {"type": "timestamp"|"scheduled"|"deadline", "date": "YYYY-MM-DD",
#                 "time": "HH:MM"|"HH:MM-HH:MM", "repeater": "+1w", "warning": "-2d",
#                 "to": "YYYY-MM-DD", "to_time": "HH:MM"}. A missing target_file is created.
#   inline_note: append "<title>: <body>" (the capture's title and its own body text, children
#                excluded, whitespace collapsed to one line), or the string "note" when given, at
#                the bottom of "target_heading"'s own body in "target_file", before its children;
#                then archive the capture into its archive file.
#   skip:        leave the capture in CAPTURE-FILE.
# Captures not named in the plan stay in CAPTURE-FILE. No capture may be named twice.
# Every touched file is copied to a working copy, all changes are made there, each changed copy is
# staged as a temporary file beside its original, and Emacs in Org mode checks each changed copy.
# Only when every action and check succeeds, and not with --dry-run, are the staged files renamed
# over the originals, keeping their permissions; any error leaves every file as it was.
# Prints one line per count, then the touched files:
#   archived: N / refiled: N / inline_note: N / skipped: N / total_processed: N /
#   remaining_captures: N / touched: FILE, ... (or "none"); --dry-run adds "dry-run: yes" first.
# Requires: bash 4.4+, emacs, GNU date.
# Exit codes: 0 success, 1 missing file, failed action, or failed validation, 2 bad usage or invalid plan.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: apply-capture-plan.sh CAPTURE-FILE PLAN-JSONL [--dry-run]" >&2
  exit 2
}
fail() {
  printf '%s\n' "apply-capture-plan: $1" >&2
  exit "${2:-1}"
}

[[ $# -ge 2 && $# -le 3 ]] || usage
file=$1
plan=$2
dry=
if [[ $# -eq 3 ]]; then
  [[ $3 == "--dry-run" ]] || usage
  dry=1
fi

command -v emacs > /dev/null 2>&1 || fail "emacs is not installed"
[[ -f ${file} ]] || fail "No such capture file: ${file}"
[[ -r ${file} ]] || fail "Cannot read: ${file}"

work=$(mktemp -d)
declare -a staged_temps=()
declare -a backups=()
# committed is read by the EXIT trap
committed=
# shellcheck disable=SC2329 # invoked by the EXIT trap
cleanup() {
  rm -rf -- "${work}"
  local t
  for t in "${staged_temps[@]}" "${backups[@]}"; do
    if [[ -n ${t} ]]; then rm -f -- "${t}"; fi
  done
  # committed only marks a finished commit; the loop above removes what is left either way.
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

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
[[ -f ${script_dir}/lib/org-heading.el ]] || fail "Missing ${script_dir}/lib/org-heading.el"

# The engine is the here-document at the end of this file.
awk 'f && /^KOS_ENGINE_END$/ {exit} f {print} /^: <<.KOS_ENGINE_END.$/ {f=1}' "${BASH_SOURCE[0]}" > "${work}/engine.el"

export KOS_PLAN_FILE=${file}
export KOS_PLAN_JSONL=${work}/plan.jsonl
export KOS_PLAN_WORK=${work}
export LC_ALL=${LC_ALL:-C.UTF-8}
status=0
emacs -Q --batch --load "${script_dir}/lib/org-heading.el" --load "${work}/engine.el" > /dev/null 2> "${work}/emacs.err" || status=$?
if [[ ${status} -ne 0 ]]; then
  grep -v '^Loading \|^Source file .* newer than byte-compiled file' "${work}/emacs.err" >&2 || true
  if [[ ${status} -eq 2 ]]; then exit 2; fi
  exit 1
fi
[[ -f ${work}/manifest && -f ${work}/summary ]] || fail "engine produced no result"

# Stage each changed working copy beside its original.
declare -a dests=() exists=() staged=()
while IFS=$'\t' read -r src dest existed; do
  [[ -n ${dest} ]] || continue
  dir=$(dirname -- "${dest}")
  [[ -d ${dir} && -w ${dir} ]] || fail "Cannot write in directory: ${dir}"
  if [[ ${existed} == 1 && ! -w ${dest} ]]; then fail "Cannot write: ${dest}"; fi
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
  if [[ -n ${dry} ]]; then printf '%s\n' "dry-run: yes"; fi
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

# Commit: back up originals, then rename staged files into place; restore on failure.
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
exit 0
# shellcheck disable=SC2317 # data only: the embedded engine, extracted by awk
: <<'KOS_ENGINE_END'
;;; capture-plan engine, embedded in apply-capture-plan.sh -*- lexical-binding: t -*-
(require 'org)
(require 'org-archive)

(defvar kos-errors nil)
(defun kos-err (code fmt &rest args)
  (push (cons code (apply #'format fmt args)) kos-errors))
(defun kos-perr (n fmt &rest args)
  (apply #'kos-err 2 (concat "plan line %d: " fmt) n args))

(defun kos-blank-p (s) (string-match-p (rx bos (* space) eos) s))
(defun kos-read-bytes (path)
  (decode-coding-string
   (with-temp-buffer
     (set-buffer-multibyte nil)
     (insert-file-contents-literally path)
     (buffer-string))
   'utf-8))

(defun kos-null-p (v) (or (null v) (eq v :null)))

(defun kos-key (path)
  "Identity of PATH: its truename when it exists, else its absolute name with the directory resolved."
  (if (file-exists-p path)
      (file-truename path)
    (concat (file-name-as-directory (directory-file-name (file-truename (file-name-directory (expand-file-name path)))))
            (file-name-nondirectory path))))

;; ---------- files ----------
;; Each touched real file gets a working copy in its own directory under work/files,
;; keeping its basename so Org derives the same archive name and category.
(defvar kos-files (make-hash-table :test 'equal)) ; key -> plist
(defvar kos-file-seq 0)

(defun kos-register (path role)
  "Register PATH (role 'capture, 'archive, or 'target). Return its plist."
  (let* ((key (kos-key path))
         (f (gethash key kos-files)))
    (unless f
      (setq kos-file-seq (1+ kos-file-seq))
      (let* ((abs (expand-file-name path))
             (dir (expand-file-name (format "files/%d" kos-file-seq) (getenv "KOS_PLAN_WORK")))
             (work (expand-file-name (file-name-nondirectory abs) dir))
             (exists (file-exists-p abs)))
        (when (and exists (not (file-regular-p abs)))
          (error "Not a regular file: %s" path))
        (when (and exists (not (file-readable-p abs)))
          (error "Cannot read: %s" path))
        (make-directory dir t)
        (if exists (copy-file abs work t t) (write-region "" nil work nil 'silent))
        (setq f (list :key key :path abs :given path :work work :exists exists
                      :role role :changed nil :buffer nil))
        (puthash key f kos-files)))
    f))

(defun kos-seq (f) (string-to-number (file-name-nondirectory (directory-file-name (file-name-directory (plist-get f :work))))))

(defun kos-buf (f)
  (let ((b (plist-get f :buffer)))
    (unless (and b (buffer-live-p b))
      (setq b (find-file-noselect (plist-get f :work)))
      (with-current-buffer b
        (unless (derived-mode-p 'org-mode) (org-mode))
        (setq buffer-save-without-query t))
      (plist-put f :buffer b))
    b))

;; ---------- capture index ----------
(defun kos-top-headings ()
  "In the current buffer, list (INDEX LINE TITLE MARKER) for each top-level heading."
  (let (result (i 0))
    (org-with-wide-buffer
     (goto-char (point-min))
     (while (re-search-forward org-heading-regexp nil t)
       (org-back-to-heading t)
       (when (= (org-current-level) 1)
         (setq i (1+ i))
         (push (list i (line-number-at-pos) (org-get-heading t t t t) (point-marker)) result))
       (goto-char (line-end-position))))
    (nreverse result)))

;; ---------- plan parsing ----------
(defun kos-get (obj key) (cdr (assq key obj)))
(defun kos-has (obj key) (and (assq key obj) t))

(defun kos-string-field (obj key n)
  "Return string value of KEY or nil when absent/null. Record errors."
  (let ((v (kos-get obj key)))
    (cond ((kos-null-p v) nil)
          ((not (stringp v)) (kos-perr n "\"%s\" must be a string" key) nil)
          ((kos-blank-p v) (kos-perr n "\"%s\" is empty" key) nil)
          ((string-match-p "[\n\r]" v) (kos-perr n "\"%s\" contains a line break" key) nil)
          (t v))))

(defconst kos-allowed
  '((archive . (index line title action))
    (skip . (index line title action))
    (inline_note . (index line title action target_file target_heading note))
    (refile . (index line title action target_file target_heading new_title tags date keep_priority))))
(defconst kos-date-keys '(type date time repeater warning to to_time))

(defun kos-is-date (s) (string-match-p (rx bos (= 4 digit) "-" (= 2 digit) "-" (= 2 digit) eos) s))
(defun kos-hm-p (s) (and (string-match-p (rx bos (any "0-2") digit ":" (any "0-5") digit eos) s)
                         (<= (string-to-number (substring s 0 2)) 23)))
(defun kos-hm-range-p (s) (and (= (length s) 11) (string-equal (substring s 5 6) "-")
                              (kos-hm-p (substring s 0 5)) (kos-hm-p (substring s 6))))
(defun kos-minutes (s) (+ (* 60 (string-to-number (substring s 0 2))) (string-to-number (substring s 3 5))))
(defun kos-repeater-p (s) (string-match-p (rx bos (or ".+" "++" "+") (+ digit) (any "hdwmy") eos) s))
(defun kos-warning-p (s) (string-match-p (rx bos (or "--" "-") (+ digit) (any "hdwmy") eos) s))
(defun kos-valid-date (s)
  (and (kos-is-date s)
       (with-temp-buffer
         (and (zerop (call-process "date" nil t nil "-d" s "+%Y-%m-%d"))
              (string-equal (string-trim (buffer-string)) s)))))
(defun kos-day-seconds (s) (floor (float-time (date-to-time (concat s "T12:00:00Z")))))

(defun kos-check-date (d n)
  "Validate date object D. Return normalized plist or nil."
  (cond
   ((not (and (listp d) (or (null d) (consp (car d))))) (kos-perr n "\"date\" must be an object") nil)
   (t
    (let ((bad nil))
      (dolist (cell d)
        (unless (and (consp cell) (memq (car cell) kos-date-keys))
          (kos-perr n "unknown key in \"date\": %s" (if (consp cell) (car cell) cell))
          (setq bad t)))
      (let ((type (kos-string-field d 'type n))
            (date (kos-string-field d 'date n))
            (time (kos-string-field d 'time n))
            (repeater (kos-string-field d 'repeater n))
            (warning (kos-string-field d 'warning n))
            (to (kos-string-field d 'to n))
            (to-time (kos-string-field d 'to_time n)))
        (dolist (k '(type date))
          (unless (kos-has d k) (kos-perr n "\"date\" needs \"%s\"" k) (setq bad t)))
        (when (and type (not (member type '("timestamp" "scheduled" "deadline"))))
          (kos-perr n "date type must be timestamp, scheduled, or deadline: %s" type) (setq bad t))
        (when date
          (cond ((not (kos-is-date date)) (kos-perr n "date must be YYYY-MM-DD: %s" date) (setq bad t))
                ((not (kos-valid-date date)) (kos-perr n "invalid date: %s" date) (setq bad t))))
        (when (and time (not (or (kos-hm-p time) (kos-hm-range-p time))))
          (kos-perr n "time must be HH:MM or HH:MM-HH:MM: %s" time) (setq bad t))
        (when (and repeater (not (kos-repeater-p repeater)))
          (kos-perr n "repeater must look like +1w, ++1d, or .+1m: %s" repeater) (setq bad t))
        (when (and warning (not (kos-warning-p warning)))
          (kos-perr n "warning must look like -5d or --2d: %s" warning) (setq bad t))
        (when to
          (cond ((not (kos-is-date to)) (kos-perr n "\"to\" must be YYYY-MM-DD: %s" to) (setq bad t))
                ((not (kos-valid-date to)) (kos-perr n "invalid date: %s" to) (setq bad t))))
        (when (and to-time (not to)) (kos-perr n "\"to_time\" needs \"to\"") (setq bad t))
        (when (and to-time (not (kos-hm-p to-time)))
          (kos-perr n "to_time must be HH:MM: %s" to-time) (setq bad t))
        (unless bad
          (when (and warning (string-equal type "timestamp"))
            (kos-perr n "warning periods apply only to scheduled and deadline") (setq bad t))
          (when (and to (not (string-equal type "timestamp")))
            (kos-perr n "org does not keep a date range on a SCHEDULED or DEADLINE; use type timestamp") (setq bad t))
          (when (and to time (kos-hm-range-p time))
            (kos-perr n "use \"to\" for a date range, or HH:MM-HH:MM for a same-day time range, not both") (setq bad t))
          (when (and to repeater)
            (kos-perr n "a date range cannot have a repeater") (setq bad t))
          (when (and time (kos-hm-range-p time)
                     (<= (kos-minutes (substring time 6)) (kos-minutes (substring time 0 5))))
            (kos-perr n "end must not come before the start") (setq bad t))
          (when (and to (not bad))
            (let ((a (kos-day-seconds date)) (b (kos-day-seconds to)))
              (cond ((< b a) (kos-perr n "end must not come before the start") (setq bad t))
                    ((= b a)
                     (cond ((or (null time) (null to-time))
                            (kos-perr n "a same-day range needs start and end times") (setq bad t))
                           ((not (kos-hm-p time))
                            (kos-perr n "use HH:MM with \"to\", or HH:MM-HH:MM without \"to\"") (setq bad t))
                           ((<= (kos-minutes to-time) (kos-minutes time))
                            (kos-perr n "end must not come before the start") (setq bad t))
                           (t (setq time (concat time "-" to-time) to nil to-time nil))))))))
        (unless bad
          (list :type type :date date :time (or time "") :repeater (or repeater "")
                :warning (or warning "") :to (or to "") :to-time (or to-time ""))))))))

(defun kos-parse-plan (path)
  (let ((n 0) items)
    (dolist (line (split-string (kos-read-bytes path) "\n"))
      (setq n (1+ n))
      (unless (kos-blank-p line)
        (let ((obj (condition-case nil (json-parse-string line :object-type 'alist)
                     (error (kos-perr n "invalid JSON") 'bad))))
          (cond
           ((eq obj 'bad) nil)
           ((not (and (listp obj) (or (null obj) (consp (car obj)))))
            (kos-perr n "not a JSON object"))
           (t
            (let* ((action (kos-get obj 'action))
                   (item (list :n n)))
              (cond
               ((not (stringp action)) (kos-perr n "missing or non-string \"action\""))
               ((not (assq (intern action) kos-allowed))
                (kos-perr n "unknown action: %s" action))
               (t
                (setq item (plist-put item :action (intern action)))
                (dolist (cell obj)
                  (unless (memq (car cell) (cdr (assq (intern action) kos-allowed)))
                    (kos-perr n "unknown key for action %s: %s" action (car cell))))
                (let ((index (kos-get obj 'index))
                      (line* (kos-get obj 'line)))
                  (when (kos-null-p index) (setq index nil))
                  (when (kos-null-p line*) (setq line* nil))
                  (unless (or index line*) (kos-perr n "needs \"index\" or \"line\""))
                  (when (and index (not (and (integerp index) (>= index 1))))
                    (kos-perr n "\"index\" must be a positive integer") (setq index nil))
                  (when (and line* (not (and (integerp line*) (>= line* 1))))
                    (kos-perr n "\"line\" must be a positive integer") (setq line* nil))
                  (setq item (plist-put item :index index))
                  (setq item (plist-put item :line line*)))
                (when (kos-has obj 'title)
                  (let ((ti (kos-get obj 'title)))
                    (if (stringp ti)
                        (setq item (plist-put item :title ti) item (plist-put item :has-title t))
                      (kos-perr n "\"title\" must be a string"))))
                (pcase (intern action)
                  ('refile
                   (let ((tf (kos-string-field obj 'target_file n)))
                     (unless tf (kos-perr n "refile needs \"target_file\""))
                     (setq item (plist-put item :target-file tf)))
                   (setq item (plist-put item :target-heading (kos-string-field obj 'target_heading n)))
                   (when (kos-has obj 'new_title)
                     (let ((nt (kos-get obj 'new_title)))
                       (unless (kos-null-p nt)
                         (if (and (stringp nt) (not (kos-blank-p nt)) (not (string-match-p "[\n\r]" nt)))
                             (setq item (plist-put item :new-title nt))
                           (kos-perr n "\"new_title\" must be a non-empty single-line string")))))
                   (when (and (kos-has obj 'tags) (not (kos-null-p (kos-get obj 'tags))))
                     (let ((tags (kos-get obj 'tags)))
                       (cond
                        ((not (or (listp tags) (vectorp tags)))
                         (kos-perr n "\"tags\" must be an array of strings"))
                        (t (let (clean)
                             (dolist (tg (append tags nil))
                               (if (not (stringp tg))
                                   (kos-perr n "\"tags\" must be an array of strings")
                                 (let ((c (string-trim tg ":+" ":+")))
                                   (if (or (string-empty-p c)
                                           (not (string-match-p (rx bos (+ (any alnum "_@#%")) eos) c)))
                                       (kos-perr n "invalid tag: %s" tg)
                                     (push c clean)))))
                             (setq item (plist-put item :tags (nreverse clean))))))))
                   (when (and (kos-has obj 'keep_priority) (not (kos-null-p (kos-get obj 'keep_priority))))
                     (let ((kp (kos-get obj 'keep_priority)))
                       (cond ((eq kp t) (setq item (plist-put item :keep-priority t)))
                             ((eq kp :false) nil)
                             (t (kos-perr n "\"keep_priority\" must be true or false")))))
                   (when (and (kos-has obj 'date) (not (kos-null-p (kos-get obj 'date))))
                     (setq item (plist-put item :date (kos-check-date (kos-get obj 'date) n)))))
                  ('inline_note
                   (let ((tf (kos-string-field obj 'target_file n))
                         (th (kos-string-field obj 'target_heading n)))
                     (unless tf (kos-perr n "inline_note needs \"target_file\""))
                     (unless th (kos-perr n "inline_note needs \"target_heading\""))
                     (setq item (plist-put item :target-file tf))
                     (setq item (plist-put item :target-heading th)))
                   (when (and (kos-has obj 'note) (not (kos-null-p (kos-get obj 'note))))
                     (let ((no (kos-get obj 'note)))
                       (if (stringp no)
                           (setq item (plist-put item :note no) item (plist-put item :has-note t))
                         (kos-perr n "\"note\" must be a string")))))
                  (_ nil))
                (push item items)))))))))
    (nreverse items)))

;; ---------- date stamps (as set-date.sh) ----------
(defun kos-one-stamp (date time repeater warning)
  (let* ((start-time (if (string-match "^\\([0-9][0-9]:[0-9][0-9]\\)-" time)
                         (match-string 1 time)
                       time))
         (raw (if (string-empty-p start-time) date (concat date " " start-time)))
         (etime (org-time-string-to-time raw)))
    (unless etime (error "Invalid date: %s" date))
    (let ((system-time-locale "C"))
      (unless (string-equal (format-time-string "%Y-%m-%d" etime) date)
        (error "Invalid date: %s" date))
      (concat "<" date " " (format-time-string "%a" etime)
              (if (string-empty-p time) "" (concat " " time))
              (if (string-empty-p repeater) "" (concat " " repeater))
              (if (string-empty-p warning) "" (concat " " warning))
              ">"))))
(defun kos-make-stamp (d)
  (if (string-empty-p (plist-get d :to))
      (kos-one-stamp (plist-get d :date) (plist-get d :time) (plist-get d :repeater) (plist-get d :warning))
    (concat (kos-one-stamp (plist-get d :date) (plist-get d :time) "" "")
            "--"
            (kos-one-stamp (plist-get d :to) (plist-get d :to-time) "" ""))))

;; ---------- operations ----------
(defun kos-own-body ()
  "Body text of the entry at point, without planning, drawers, or children."
  (org-back-to-heading t)
  (let* ((beg (save-excursion (org-end-of-meta-data t) (point)))
         (sub-end (save-excursion (org-end-of-subtree t t) (point)))
         (child (save-excursion
                  (goto-char beg)
                  (if (re-search-forward org-heading-regexp sub-end t)
                      (line-beginning-position)
                    sub-end))))
    (if (< beg child) (buffer-substring-no-properties beg child) "")))

(defvar kos-archive nil)
(defvar kos-cap nil)

(defun kos-ensure-archive ()
  "Return the archive file plist for the capture file, registering it on first use."
  (unless kos-archive
    (let* ((cb (kos-buf kos-cap))
           (loc (with-current-buffer cb
                  (org-archive--compute-location org-archive-location)))
           (afile (car loc))
           (real (expand-file-name (file-name-nondirectory afile)
                                   (file-name-directory (plist-get kos-cap :path)))))
      (unless (string-equal (file-name-directory (expand-file-name afile))
                            (file-name-as-directory (file-name-directory (plist-get kos-cap :work))))
        (error "Archive location outside the capture file's directory is not supported: %s" afile))
      (when (org-string-nw-p (cdr loc))
        (error "Archiving under a heading in the archive file is not supported: %s" (cdr loc)))
      (setq kos-archive (kos-register real 'archive))
      (plist-put kos-archive :given (concat (plist-get kos-cap :given) "_archive"))
      (unless (plist-get kos-archive :exists)
        ;; Leave the working copy absent so org-archive writes its new-file header.
        (delete-file (plist-get kos-archive :work)))
      (with-current-buffer cb
        (setq org-archive-location
              (concat (plist-get kos-archive :work) "::" (or (cdr loc) ""))))))
  kos-archive)

(defun kos-do-archive (marker)
  (let ((a (kos-ensure-archive)))
    (with-current-buffer (kos-buf kos-cap)
      (goto-char marker)
      (org-back-to-heading t)
      (let ((inhibit-message t)) (org-archive-subtree))
      (plist-put kos-cap :changed t))
    (plist-put a :changed t)
    (let ((ab (find-buffer-visiting (plist-get a :work))))
      (when ab (plist-put a :buffer ab)))))

(defun kos-fix-archive-names ()
  "Rewrite the working copy paths that org-archive wrote into the archive as the real paths."
  (when (and kos-archive (plist-get kos-archive :changed))
    (let ((ab (kos-buf kos-archive))
          (work (file-truename (plist-get kos-cap :work)))
          (work2 (plist-get kos-cap :work))
          (real (plist-get kos-cap :path)))
      (with-current-buffer ab
        (dolist (w (delete-dups (list work work2)))
          (dolist (p (list (cons (concat ":ARCHIVE_FILE: " w) (concat ":ARCHIVE_FILE: " real))
                           (cons (concat "Archived entries from file " w)
                                 (concat "Archived entries from file " real))))
            (goto-char (point-min))
            (while (search-forward (car p) nil t)
              (replace-match (cdr p) t t))))))))

(defun kos-check-target-not-capture (tf n)
  (let ((k (kos-key tf)))
    (when (or (string-equal k (plist-get kos-cap :key))
              (and kos-archive (string-equal k (plist-get kos-archive :key)))
              (string-equal k (kos-key (concat (plist-get kos-cap :path) "_archive"))))
      (error "plan line %d: target_file is the capture file or its archive: %s" n tf))))

(defun kos-apply-refile (item marker)
  (let* ((n (plist-get item :n))
         (tf (plist-get item :target-file))
         (th (plist-get item :target-heading)))
    (kos-check-target-not-capture tf n)
    (unless (or (file-exists-p tf) (file-directory-p (file-name-directory (expand-file-name tf))))
      (error "plan line %d: no such directory for target_file: %s" n tf))
    (let* ((tgt (kos-register tf 'target))
           (db (kos-buf tgt))
           (sb (kos-buf kos-cap)))
      (when (and th (not (string-empty-p th)))
        (with-current-buffer db
          (condition-case err (kos-find-heading th)
            (error (error "plan line %d: %s" n (error-message-string err))))))
      (with-current-buffer sb
        (goto-char marker)
        (org-back-to-heading t)
        (unless (plist-get item :keep-priority)
          (when (org-element-property :priority (org-element-at-point))
            (let ((inhibit-message t)) (org-priority 'remove))))
        (goto-char marker)
        (org-back-to-heading t)
        (let ((nt (plist-get item :new-title)))
          (when (and nt (not (string-equal nt (org-get-heading t t t t))))
            (kos-reattach-properties)
            (goto-char marker)
            (org-back-to-heading t)
            (org-edit-headline nt)
            (goto-char marker)
            (org-back-to-heading t)
            (unless (string-equal (org-get-heading t t t t) nt)
              (error "plan line %d: new_title cannot be stored as a heading title: %s" n nt))))
        (goto-char marker)
        (org-back-to-heading t)
        (dolist (tg (plist-get item :tags))
          (org-toggle-tag tg 'on))
        (goto-char marker)
        (org-back-to-heading t)
        (let ((d (plist-get item :date)))
          (when d
            (let ((stamp (kos-make-stamp d)))
              (pcase (plist-get d :type)
                ("scheduled" (let ((inhibit-message t)) (org-schedule nil stamp)))
                ("deadline" (let ((inhibit-message t)) (org-deadline nil stamp)))
                (_ (org-end-of-meta-data t)
                   (unless (bolp) (insert "\n"))
                   (insert stamp "\n")))))))
      (with-current-buffer sb
        (goto-char marker)
        (org-back-to-heading t)
        (let ((inhibit-message t)) (org-cut-subtree)))
      (with-current-buffer db
        (if (or (null th) (string-empty-p th))
            (progn
              (goto-char (point-max))
              (unless (or (bobp) (bolp)) (insert "\n"))
              (org-paste-subtree 1))
          (goto-char (kos-find-heading th))
          (let ((level (org-current-level)))
            (org-end-of-subtree t t)
            (unless (bolp) (insert "\n"))
            (org-paste-subtree (1+ level))))
        (unless (or (bobp) (bolp)) (insert "\n")))
      (plist-put kos-cap :changed t)
      (plist-put tgt :changed t))))

(defun kos-apply-inline (item marker)
  (let* ((n (plist-get item :n))
         (tf (plist-get item :target-file))
         (th (plist-get item :target-heading))
         note)
    (kos-check-target-not-capture tf n)
    (unless (file-regular-p tf)
      (error "plan line %d: no such target_file: %s" n tf))
    (let* ((tgt (kos-register tf 'target))
           (db (kos-buf tgt)))
      (with-current-buffer db
        (condition-case err (kos-find-heading th)
          (error (error "plan line %d: %s" n (error-message-string err)))))
      (with-current-buffer (kos-buf kos-cap)
        (goto-char marker)
        (org-back-to-heading t)
        (if (plist-get item :has-note)
            (setq note (plist-get item :note))
          (setq note (concat (org-get-heading t t t t) ": "
                             (string-trim (replace-regexp-in-string "[[:space:]]+" " " (kos-own-body)))))))
      (with-current-buffer db
        (goto-char (kos-find-heading th))
        (org-back-to-heading t)
        (let* ((beg (save-excursion (org-end-of-meta-data t) (point)))
               (sub-end (save-excursion (org-end-of-subtree t t) (point)))
               (child (save-excursion
                        (goto-char beg)
                        (if (re-search-forward org-heading-regexp sub-end t)
                            (line-beginning-position)
                          sub-end))))
          (goto-char child)
          (while (and (> (point) beg)
                      (save-excursion (forward-line -1)
                                      (and (>= (point) beg) (looking-at-p (rx (* blank) eol)))))
            (forward-line -1))
          (unless (or (bobp) (bolp)) (insert "\n"))
          (insert note)
          (unless (string-suffix-p "\n" note) (insert "\n")))
        (plist-put tgt :changed t))
      (kos-do-archive marker))))

;; ---------- main ----------
(defun kos-main ()
  (let* ((file (getenv "KOS_PLAN_FILE"))
         (plan (kos-parse-plan (getenv "KOS_PLAN_JSONL")))
         (inhibit-message t))
    (when kos-errors (throw 'kos-done nil))
    (setq kos-cap (kos-register file 'capture))
    (let* ((cb (kos-buf kos-cap))
           (tops (with-current-buffer cb (kos-top-headings)))
           (by-line (make-hash-table))
           (used (make-hash-table))
           (resolved nil)
           (counts (list :archive 0 :refile 0 :inline_note 0 :skip 0)))
      (dolist (h tops) (puthash (nth 1 h) h by-line))
      (dolist (item plan)
        (let* ((n (plist-get item :n))
               (index (plist-get item :index))
               (line (plist-get item :line))
               (hi (and index (<= index (length tops)) (nth (1- index) tops)))
               (hl (and line (gethash line by-line)))
               (h nil))
          (when (and index (> index (length tops)))
            (kos-perr n "index %d is out of range; %s has %d top-level captures" index file (length tops)))
          (when (and line (not hl))
            (kos-perr n "line %d is not the start of a top-level capture in %s" line file))
          (cond ((and hi hl)
                 (if (eq (nth 3 hi) (nth 3 hl)) (setq h hi)
                   (kos-perr n "index %d and line %d name different captures" index line)))
                (hi (setq h hi))
                (hl (setq h hl)))
          (when h
            (when (and (plist-get item :has-title)
                       (not (string-equal (plist-get item :title) (nth 2 h))))
              (kos-err 1 "plan line %d: title mismatch: capture %d (line %d) is \"%s\", not \"%s\""
                       n (nth 0 h) (nth 1 h) (nth 2 h) (plist-get item :title)))
            (let ((prev (gethash (nth 0 h) used)))
              (if prev
                  (kos-err 1 "plan line %d: capture %d (line %d) is already named on plan line %d" n (nth 0 h) (nth 1 h) prev)
                (puthash (nth 0 h) n used)))
            (push (cons item h) resolved))))
      (when kos-errors (throw 'kos-done nil))
      (setq resolved (nreverse resolved))
      (dolist (r resolved)
        (let ((item (car r)) (h (cdr r)) (a nil))
          (setq a (plist-get item :action))
          (pcase a
            ('archive (kos-do-archive (nth 3 h)))
            ('refile (kos-apply-refile item (nth 3 h)))
            ('inline_note (kos-apply-inline item (nth 3 h)))
            ('skip nil))
          (let ((k (intern (concat ":" (symbol-name a))))) (plist-put counts k (1+ (plist-get counts k))))))
      (kos-fix-archive-names)
      (let (changed)
        (maphash (lambda (_ f) (when (plist-get f :changed) (push f changed))) kos-files)
        (setq changed (sort changed (lambda (a b) (< (kos-seq a) (kos-seq b)))))
        (dolist (f changed)
          (with-current-buffer (kos-buf f)
            (let ((coding-system-for-write 'utf-8-unix))
              (write-region (point-min) (point-max) (plist-get f :work) nil 'silent))))
        (dolist (f changed)
          (with-temp-buffer
            (insert-file-contents (plist-get f :work))
            (org-mode)
            (goto-char (point-min))
            (while (re-search-forward org-heading-regexp nil t)
              (org-back-to-heading t)
              (unless (org-get-heading t t t t)
                (error "Unparseable heading in %s" (plist-get f :path)))
              (goto-char (line-end-position)))))
        (let* ((remaining (with-temp-buffer
                            (insert-file-contents (plist-get kos-cap :work))
                            (org-mode)
                            (mapcar (lambda (h) (nth 2 h)) (kos-top-headings))))
               (moved-idx (mapcar (lambda (r) (nth 0 (cdr r)))
                                  (seq-remove (lambda (r) (eq (plist-get (car r) :action) 'skip)) resolved)))
               (expect (mapcar (lambda (h) (nth 2 h))
                               (seq-remove (lambda (h) (memq (nth 0 h) moved-idx)) tops))))
          (unless (equal remaining expect)
            (error "Remaining captures in %s are not the expected ones" file))
          (with-temp-file (expand-file-name "manifest" (getenv "KOS_PLAN_WORK"))
            (dolist (f changed)
              (insert (format "%s\t%s\t%s\n" (plist-get f :work) (if (and (plist-get f :exists) (file-symlink-p (plist-get f :given))) (file-truename (plist-get f :given)) (plist-get f :given))
                              (if (plist-get f :exists) "1" "0")))))
          (with-temp-file (expand-file-name "summary" (getenv "KOS_PLAN_WORK"))
            (insert (format "archived: %d\nrefiled: %d\ninline_note: %d\nskipped: %d\ntotal_processed: %d\nremaining_captures: %d\n"
                            (plist-get counts :archive) (plist-get counts :refile)
                            (plist-get counts :inline_note) (plist-get counts :skip)
                            (length plan) (length remaining)))))))))

(condition-case err
    (catch 'kos-done (kos-main))
  (error (message "apply-capture-plan: %s" (error-message-string err)) (kill-emacs 1)))
(when kos-errors
  (let ((code 1))
    (dolist (e (reverse kos-errors))
      (when (= (car e) 2) (setq code 2))
      (message "apply-capture-plan: %s" (cdr e)))
    (kill-emacs code)))
KOS_ENGINE_END
