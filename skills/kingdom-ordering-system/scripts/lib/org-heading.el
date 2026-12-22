;;; org-heading.el --- shared Org heading helpers for the kingdom-ordering-system scripts -*- lexical-binding: t -*-
;; Loaded with emacs --load from the scripts beside lib/: set-todo, set-tag, set-priority,
;; set-date, set-property, rename-heading, add-heading, refile-heading, archive-heading,
;; and clean-dependencies.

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
(defun kos-reattach-properties ()
  "Merge every :PROPERTIES: drawer in the entry at point into one drawer right after the heading and its planning line."
  (org-back-to-heading t)
  (let* ((limit (save-excursion (org-end-of-subtree t t) (point)))
         (meta (save-excursion
                 (forward-line 1)
                 (when (looking-at org-planning-line-re) (forward-line 1))
                 (point)))
         drawers lines)
    (save-excursion
      (goto-char meta)
      (while (and (< (point) limit) (not (looking-at org-heading-regexp)))
        (if (not (looking-at "^[ \t]*:PROPERTIES:[ \t]*$"))
            (forward-line 1)
          (let* ((start (point))
                (close (save-excursion
                         (forward-line 1)
                         (let ((c (and (re-search-forward "^[ \t]*:END:[ \t]*$" limit t) (point))))
                           (and c
                                (let ((p (save-excursion
                                       (goto-char (match-beginning 0))
                                       (re-search-backward "^[ \t]*:PROPERTIES:[ \t]*$" nil t))))
                                  (and p (= p start)))
                                c)))))
            (if (not close)
                (forward-line 1)
              (goto-char close)
              (push (cons start (line-beginning-position 2)) drawers)
              (forward-line 1))))))
    (setq drawers (nreverse drawers))
    (when (and drawers
               (or (cdr drawers)
                   (/= (caar drawers) meta)
                   (save-excursion
                     (goto-char meta)
                     (skip-chars-forward " \t")
                     (/= (point) (line-beginning-position)))))
      (dolist (dw drawers)
        (dolist (l (split-string (buffer-substring-no-properties (car dw) (cdr dw)) "\n" t))
          (unless (string-match-p "^[ \t]*:\\(?:PROPERTIES\\|END\\):[ \t]*$" l)
            (push (replace-regexp-in-string "\\`[ \t]+" "" l) lines))))
      (setq lines (nreverse lines))
      (dolist (dw (reverse drawers))
        (let ((start (car dw)))
          (delete-region start (cdr dw))
          (goto-char start)
          (while (and (> (point) meta)
                      (looking-at-p "[ \t]*$")
                      (save-excursion (forward-line -1) (looking-at-p "[ \t]*$")))
            (forward-line -1)
            (delete-region (point) (line-beginning-position 2)))))
      (goto-char meta)
      (while (and (looking-at-p "[ \t]*$") (not (eobp))
                  (save-excursion (forward-line 1)
                                  (and (< (point) limit) (not (looking-at org-heading-regexp)))))
        (delete-region (point) (line-beginning-position 2)))
      (goto-char meta)
      (insert ":PROPERTIES:\n" (mapconcat (function identity) lines "\n") "\n:END:\n"))))

(provide (quote org-heading))
;;; org-heading.el ends here
