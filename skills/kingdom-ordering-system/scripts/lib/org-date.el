;;; org-date.el --- shared date validation and Org timestamp helpers -*- lexical-binding: t -*-
;; Loaded with emacs --load from set-heading.sh (date) and captures.sh (apply).

(require 'org)

(defun kos-is-date (s) (string-match-p (rx bos (= 4 digit) "-" (= 2 digit) "-" (= 2 digit) eos) s))
(defun kos-hm-p (s) (and (string-match-p (rx bos (any "0-2") digit ":" (any "0-5") digit eos) s)
                         (<= (string-to-number (substring s 0 2)) 23)))
(defun kos-hm-range-p (s) (and (= (length s) 11) (string-equal (substring s 5 6) "-")
                               (kos-hm-p (substring s 0 5)) (kos-hm-p (substring s 6))))
(defun kos-minutes (s) (+ (* 60 (string-to-number (substring s 0 2))) (string-to-number (substring s 3 5))))
(defun kos-repeater-p (s) (string-match-p (rx bos (or ".+" "++" "+") (+ digit) (any "hdwmy") eos) s))
(defun kos-warning-p (s) (string-match-p (rx bos (or "--" "-") (+ digit) (any "hdwmy") eos) s))

(defun kos-valid-date (s)
  "Return non-nil if S is a real YYYY-MM-DD calendar date (checked via GNU date)."
  (and (kos-is-date s)
       (with-temp-buffer
         (and (zerop (call-process "date" nil t nil "-d" s "+%Y-%m-%d"))
              (string-equal (string-trim (buffer-string)) s)))))

(defun kos-day-seconds (s) (floor (float-time (date-to-time (concat s "T12:00:00Z")))))

(defun kos-validate-date-spec (type date time repeater warning to to-time &optional err-fn)
  "Validate date fields and return normalized plist, or nil on error.
Empty strings are treated as absent. When ERR-FN is omitted, signals an error on invalid input."
  (let* ((ef (or err-fn (lambda (fmt &rest args) (apply #'error fmt args))))
         (bad nil)
         (norm (lambda (v) (if (or (null v) (string-empty-p v)) nil v)))
         (type (funcall norm type))
         (date (funcall norm date))
         (time (funcall norm time))
         (repeater (funcall norm repeater))
         (warning (funcall norm warning))
         (to (funcall norm to))
         (to-time (funcall norm to-time))
         (fail (lambda (fmt &rest args) (setq bad t) (apply ef fmt args))))
    (when (and type (not (member type '("timestamp" "scheduled" "deadline"))))
      (funcall fail "date type must be timestamp, scheduled, or deadline: %s" type))
    (when date
      (cond ((not (kos-is-date date)) (funcall fail "date must be YYYY-MM-DD: %s" date))
            ((not (kos-valid-date date)) (funcall fail "invalid date: %s" date))))
    (when (and time (not (or (kos-hm-p time) (kos-hm-range-p time))))
      (funcall fail "time must be HH:MM or HH:MM-HH:MM: %s" time))
    (when (and repeater (not (kos-repeater-p repeater)))
      (funcall fail "repeater must look like +1w, ++1d, or .+1m: %s" repeater))
    (when (and warning (not (kos-warning-p warning)))
      (funcall fail "warning must look like -5d or --2d: %s" warning))
    (when to
      (cond ((not (kos-is-date to)) (funcall fail "\"to\" must be YYYY-MM-DD: %s" to))
            ((not (kos-valid-date to)) (funcall fail "invalid date: %s" to))))
    (when (and to-time (not to))
      (funcall fail "\"to_time\" needs \"to\""))
    (when (and to-time (not (kos-hm-p to-time)))
      (funcall fail "to_time must be HH:MM: %s" to-time))
    (unless bad
      (when (and warning (string-equal type "timestamp"))
        (funcall fail "warning periods apply only to scheduled and deadline"))
      (when (and to (not (string-equal type "timestamp")))
        (funcall fail "org does not keep a date range on a SCHEDULED or DEADLINE; use type timestamp"))
      (when (and to time (kos-hm-range-p time))
        (funcall fail "use \"to\" for a date range, or HH:MM-HH:MM for a same-day time range, not both"))
      (when (and to repeater)
        (funcall fail "a date range cannot have a repeater"))
      (when (and time (kos-hm-range-p time)
                 (<= (kos-minutes (substring time 6)) (kos-minutes (substring time 0 5))))
        (funcall fail "end must not come before the start"))
      (when (and to (not bad))
        (let ((a (kos-day-seconds date)) (b (kos-day-seconds to)))
          (cond ((< b a) (funcall fail "end must not come before the start"))
                ((= b a)
                 (cond ((or (null time) (null to-time))
                        (funcall fail "a same-day range needs start and end times"))
                       ((not (kos-hm-p time))
                        (funcall fail "use HH:MM with \"to\", or HH:MM-HH:MM without \"to\""))
                       ((<= (kos-minutes to-time) (kos-minutes time))
                        (funcall fail "end must not come before the start"))
                       (t (setq time (concat time "-" to-time) to nil to-time nil))))))))
    (unless bad
      (list :type type :date date :time (or time "") :repeater (or repeater "")
            :warning (or warning "") :to (or to "") :to-time (or to-time "")))))

(defun kos-one-stamp (date time repeater warning)
  "Build a single active Org timestamp string."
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
  "Build an Org timestamp or date-range string from normalized date plist D."
  (if (string-empty-p (plist-get d :to))
      (kos-one-stamp (plist-get d :date) (plist-get d :time) (plist-get d :repeater) (plist-get d :warning))
    (concat (kos-one-stamp (plist-get d :date) (plist-get d :time) "" "")
            "--"
            (kos-one-stamp (plist-get d :to) (plist-get d :to-time) "" ""))))

(defun kos-apply-date (d)
  "Apply normalized date plist D to the Org heading at point."
  (let ((stamp (kos-make-stamp d)))
    (pcase (plist-get d :type)
      ("scheduled" (let ((inhibit-message t)) (org-schedule nil stamp)))
      ("deadline" (let ((inhibit-message t)) (org-deadline nil stamp)))
      ("timestamp"
       (org-end-of-meta-data t)
       (unless (bolp) (insert "\n"))
       (insert stamp "\n"))
      (other (error "date type must be timestamp, scheduled, or deadline: %s" other)))))

(provide 'org-date)
;;; org-date.el ends here
