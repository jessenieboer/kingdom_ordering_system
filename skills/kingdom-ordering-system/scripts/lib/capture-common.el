;;; capture-common.el --- shared helpers for captures.sh -*- lexical-binding: t -*-
;; Loaded with emacs --load from captures.sh (list, append, apply).

(require 'org)

(defun kos-read-bytes (path)
  "Read PATH as raw bytes and decode as UTF-8."
  (decode-coding-string
   (with-temp-buffer
     (set-buffer-multibyte nil)
     (insert-file-contents-literally path)
     (buffer-string))
   'utf-8))

(defun kos-blank-p (s) (string-match-p (rx bos (* space) eos) s))
(defun kos-break-p (s) (string-match-p (rx (any "\n\r")) s))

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

(provide 'capture-common)
;;; capture-common.el ends here
