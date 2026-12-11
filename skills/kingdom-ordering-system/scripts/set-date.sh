#!/usr/bin/env bash
# Put a date on one org heading by exact title (no stars, todo state, or tags).
# Usage: set-date.sh FILE TITLE TYPE DATE [TIME] [REPEATER] [WARNING] [--to DATE [TIME]]
# TYPE is timestamp, scheduled, or deadline. DATE is YYYY-MM-DD.
# TIME is HH:MM, or HH:MM-HH:MM for a same-day time range.
# REPEATER is org syntax: +1w, ++1d, or .+1m, with units h/d/w/m/y.
# WARNING is a deadline warning or scheduled delay: -5d or --2d, same units.
# --to DATE [TIME] makes a date range (timestamp only). Optional args after DATE
# are recognized by shape and may appear in any order, except --to takes the next date.
# scheduled and deadline replace any existing value of that type.
# timestamp is inserted at the start of the heading body, after planning and the property drawer.
# Requires: bash 4.4+, GNU date, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error, 2 bad usage or invalid argument.
set -Eeuo pipefail
shopt -s inherit_errexit
usage() {
  printf '%s\n' "Usage: set-date.sh FILE TITLE TYPE DATE [TIME] [REPEATER] [WARNING] [--to DATE [TIME]]" >&2
  exit 2
}
if [[ $# -lt 4 ]]; then
  usage
fi

file=$1
title=$2
type=$3
date=$4
time=
repeater=
warning=
to_date=
to_time=

is_date() { [[ $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; }
is_hm() { [[ $1 =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]; }
is_time_range() { [[ $1 =~ ^([01][0-9]|2[0-3]):[0-5][0-9]-([01][0-9]|2[0-3]):[0-5][0-9]$ ]]; }
is_time_or_range() { is_hm "$1" || is_time_range "$1"; }
is_repeater() { [[ $1 =~ ^(\.\+|\+\+|\+)[0-9]+[hdwmy]$ ]]; }
is_warning() { [[ $1 =~ ^--?[0-9]+[hdwmy]$ ]]; }

valid_date() {
  local out
  if ! is_date "$1"; then
    return 1
  fi
  out=$(date -d "$1" +%Y-%m-%d 2> /dev/null) || return 1
  [[ ${out} == "$1" ]]
}

minutes() {
  local h m
  h=${1%%:*}
  m=${1##*:}
  printf '%s\n' "$((10#${h} * 60 + 10#${m}))"
}

err() {
  printf '%s\n' "set-date: $*" >&2
  exit 2
}

case ${type} in
  timestamp | scheduled | deadline) ;;
  *) err "type must be timestamp, scheduled, or deadline" ;;
esac
if ! valid_date "${date}"; then
  if is_date "${date}"; then
    err "invalid date: ${date}"
  else
    err "date must be YYYY-MM-DD"
  fi
fi

# Parse optional arguments after DATE by shape. --to consumes the next DATE and an optional TIME.
i=5
while [[ ${i} -le $# ]]; do
  arg=${!i}
  if [[ ${arg} == "--to" ]]; then
    if [[ -n ${to_date} ]]; then
      err "duplicate --to"
    fi
    i=$((i + 1))
    if [[ ${i} -gt $# ]] || ! is_date "${!i}"; then
      err "--to needs a DATE (YYYY-MM-DD)"
    fi
    to_date=${!i}
    if ! valid_date "${to_date}"; then
      err "invalid date: ${to_date}"
    fi
    if [[ $((i + 1)) -le $# ]]; then
      nxt=$((i + 1))
      if is_hm "${!nxt}"; then
        to_time=${!nxt}
        i=${nxt}
      fi
    fi
  elif is_time_or_range "${arg}"; then
    if [[ -n ${time} ]]; then
      err "duplicate time"
    fi
    time=${arg}
  elif is_repeater "${arg}"; then
    if [[ -n ${repeater} ]]; then
      err "duplicate repeater"
    fi
    repeater=${arg}
  elif is_warning "${arg}"; then
    if [[ -n ${warning} ]]; then
      err "duplicate warning"
    fi
    warning=${arg}
  else
    err "unexpected argument: ${arg}"
  fi
  i=$((i + 1))
done

if [[ -n ${warning} && ${type} == "timestamp" ]]; then
  err "warning periods apply only to scheduled and deadline"
fi
if [[ -n ${to_date} && ${type} != "timestamp" ]]; then
  err "org does not keep a date range on a SCHEDULED or DEADLINE; use type timestamp"
fi
if [[ -n ${to_date} ]] && is_time_range "${time}"; then
  err "use --to for a date range, or HH:MM-HH:MM for a same-day time range, not both"
fi
if [[ -n ${to_date} && -n ${repeater} ]]; then
  err "a date range cannot have a repeater"
fi
if is_time_range "${time}"; then
  start_hm=${time%%-*}
  end_hm=${time#*-}
  if [[ $(minutes "${end_hm}") -le $(minutes "${start_hm}") ]]; then
    err "end must not come before the start"
  fi
fi
if [[ -n ${to_date} ]]; then
  start_s=$(date -d "${date}" +%s)
  end_s=$(date -d "${to_date}" +%s)
  if [[ ${end_s} -lt ${start_s} ]]; then
    err "end must not come before the start"
  elif [[ ${end_s} -eq ${start_s} ]]; then
    # Same day: treat as a time range, or reject a pointless identical date.
    if [[ -z ${time} || -z ${to_time} ]]; then
      err "a same-day range needs start and end times"
    fi
    if ! is_hm "${time}"; then
      err "use HH:MM with --to, or HH:MM-HH:MM without --to"
    fi
    if [[ $(minutes "${to_time}") -le $(minutes "${time}") ]]; then
      err "end must not come before the start"
    fi
    time="${time}-${to_time}"
    to_date=
    to_time=
  fi
fi

if [[ ! -f ${file} ]]; then
  printf '%s\n' "No such file: ${file}" >&2
  exit 1
fi
export KOS_DATE_FILE=${file}
export KOS_DATE_TITLE=${title}
export KOS_DATE_TYPE=${type}
export KOS_DATE_DATE=${date}
export KOS_DATE_TIME=${time}
export KOS_DATE_REPEATER=${repeater}
export KOS_DATE_WARNING=${warning}
export KOS_DATE_TO_DATE=${to_date}
export KOS_DATE_TO_TIME=${to_time}
export KOS_ELPA=${KOS_ELPA:-${HOME}/.local/share/kingdom-emacs/elpa}
emacs -Q --batch --eval '(progn
  (setq backtrace-on-error-noninteractive nil make-backup-files nil org-id-track-globally nil)
  (let ((elpa (getenv "KOS_ELPA")))
    (when (and elpa (file-directory-p elpa))
      (require (quote package))
      (setq package-user-dir elpa)
      (package-initialize)))
  (require (quote org))
  (defun kos-find-heading (title)
    (let (found)
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward org-heading-regexp nil t)
          (when (string-equal (org-get-heading t t t t) title)
            (when found (error "Multiple headings titled %s in %s" title (buffer-name)))
            (setq found (line-beginning-position)))))
      (unless found (error "No heading titled %s in %s" title (buffer-name)))
      found))
  (defun kos-one-stamp (date time repeater warning)
    (let* ((start-time (if (string-match "\\`\\([0-9][0-9]:[0-9][0-9]\\)-" time)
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
  (defun kos-make-stamp (date time repeater warning to-date to-time)
    (if (string-empty-p to-date)
        (kos-one-stamp date time repeater warning)
      (concat (kos-one-stamp date time "" "")
              "--"
              (kos-one-stamp to-date to-time "" ""))))
  (condition-case err
      (let* ((file (getenv "KOS_DATE_FILE"))
             (title (getenv "KOS_DATE_TITLE"))
             (type (intern (getenv "KOS_DATE_TYPE")))
             (stamp (kos-make-stamp (getenv "KOS_DATE_DATE")
                                    (getenv "KOS_DATE_TIME")
                                    (getenv "KOS_DATE_REPEATER")
                                    (getenv "KOS_DATE_WARNING")
                                    (getenv "KOS_DATE_TO_DATE")
                                    (getenv "KOS_DATE_TO_TIME"))))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (pcase type
          ((or (quote scheduled) (quote deadline))
           (let ((inhibit-message t))
             (if (eq type (quote scheduled))
                 (org-schedule nil stamp)
               (org-deadline nil stamp))))
          ((quote timestamp)
           (org-end-of-meta-data t)
           (unless (bolp) (insert "\n"))
           (insert stamp "\n"))
          (_ (error "type must be timestamp, scheduled, or deadline")))
        (save-some-buffers t))
    (error (message "set-date: %s" (error-message-string err)) (kill-emacs 1))))'
