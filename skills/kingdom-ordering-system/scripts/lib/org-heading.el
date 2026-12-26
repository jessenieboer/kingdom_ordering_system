;;; org-heading.el --- shared Org heading helpers for the kingdom-ordering-system scripts -*- lexical-binding: t -*-
;; Loaded with emacs --load from: set-heading.sh, rename-heading.sh, add-heading.sh,
;; refile-heading.sh, archive-heading.sh, clean-dependencies.sh, captures.sh (apply), outline.sh,
;; review-benefits.sh, domain-snapshot.sh, prioritize-summary.sh, promote-todo.sh, audit-todos.sh, and file-capture.sh.

(require 'org)

(defun kos-batch-init ()
  "Set standard non-interactive Org defaults for KOS batch scripts."
  (setq make-backup-files nil
        backtrace-on-error-noninteractive nil
        org-id-track-globally nil))

(defun kos-find-heading (title)
  "Return the buffer position of the unique heading whose text equals TITLE."
  (let (found)
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward org-heading-regexp nil t)
        (when (string-equal (org-get-heading t t t t) title)
          (when found (error "Multiple headings titled %s in %s" title (buffer-name)))
          (setq found (line-beginning-position)))))
    (unless found (error "No heading titled %s in %s" title (buffer-name)))
    found))

(defun kos-heading-count (title)
  "Return the number of headings in the current buffer whose text equals TITLE."
  (let ((n 0))
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward org-heading-regexp nil t)
        (when (string-equal (org-get-heading t t t t) title)
          (setq n (1+ n)))))
    n))

(defun kos-clean-tag (tag)
  "Trim surrounding colons from TAG, validate it, and return the normalized tag."
  (let ((clean (string-trim tag ":+" ":+")))
    (when (or (string-empty-p clean)
              (not (string-match-p (rx bos (+ (any alnum "_@#%")) eos) clean)))
      (error "Invalid tag: %s" tag))
    clean))

(defun kos-normalize-priority (value &optional allow-none)
  "Normalize PRIORITY cookie VALUE to A, B, or C (or NONE when ALLOW-NONE is non-nil)."
  (let ((p (upcase (if (and (> (length value) 3)
                            (string-prefix-p "[#" value)
                            (string-suffix-p "]" value))
                       (substring value 2 -1)
                     value))))
    (cond
     ((and allow-none (string-equal p "NONE")) "NONE")
     ((member p '("A" "B" "C")) p)
     (allow-none (error "Priority must be A, B, C, or none: %s" value))
     (t (error "Priority must be A, B, or C: %s" value)))))

(defun kos-strip-worker-tags ()
  "Remove local tags starting with # (worker tags) from the heading at point, returning them."
  (let ((tags (seq-filter (lambda (tag) (string-prefix-p "#" tag)) (org-get-tags nil t))))
    (dolist (tag tags)
      (org-toggle-tag tag 'off))
    tags))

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
      (insert ":PROPERTIES:\n" (mapconcat #'identity lines "\n") "\n:END:\n"))))

(defun kos-rename-heading (new-title &optional check-dup)
  "Rename the heading at point to NEW-TITLE, preserving COMMENT keyword and re-attaching properties.
When CHECK-DUP is non-nil, reject NEW-TITLE if another heading in the current buffer already uses it."
  (when (or (string-empty-p (string-trim new-title)) (string-match-p "[\n\r]" new-title))
    (error "NEW-TITLE must be a non-empty single line: %s" new-title))
  (let ((start (line-beginning-position))
        (title (org-get-heading t t t t)))
    (org-back-to-heading t)
    (kos-reattach-properties)
    (goto-char start)
    (org-back-to-heading t)
    (unless (string-equal new-title title)
      (when (and check-dup (> (kos-heading-count new-title) 0))
        (error "A heading titled %s already exists in %s" new-title (buffer-name)))
      (let ((commented (org-element-property :commentedp (org-element-at-point))))
        (org-edit-headline new-title)
        (when commented
          (org-back-to-heading t)
          (looking-at org-complex-heading-regexp)
          (goto-char (or (match-beginning 4) (match-end 0)))
          (unless (match-beginning 4) (insert " "))
          (insert org-comment-string " ")))
      (unless (string-equal (org-get-heading t t t t) new-title)
        (error "NEW-TITLE cannot be stored as a heading title: %s" new-title)))))

(defun kos-refile-subtree (src-buf spos dst-buf target-heading)
  "Cut subtree at SPOS in SRC-BUF and paste it into DST-BUF.
With non-empty TARGET-HEADING, paste as its last child; otherwise at top level."
  (let ((tpos (unless (or (null target-heading) (string-empty-p target-heading))
                (with-current-buffer dst-buf (kos-find-heading target-heading)))))
    (when (and tpos (eq src-buf dst-buf))
      (with-current-buffer src-buf
        (save-excursion
          (goto-char spos)
          (when (and (>= tpos spos) (< tpos (save-excursion (org-end-of-subtree t t) (point))))
            (error "Target heading %s is inside the subtree being moved" target-heading)))))
    (with-current-buffer src-buf
      (goto-char spos)
      (org-back-to-heading t)
      (let ((inhibit-message t)) (org-cut-subtree)))
    (with-current-buffer dst-buf
      (if (or (null target-heading) (string-empty-p target-heading))
          (progn
            (goto-char (point-max))
            (unless (or (bobp) (bolp)) (insert "\n"))
            (org-paste-subtree 1))
        (goto-char (kos-find-heading target-heading))
        (let ((level (org-current-level)))
          (org-end-of-subtree t t)
          (unless (bolp) (insert "\n"))
          (org-paste-subtree (1+ level))))
      (unless (or (bobp) (bolp)) (insert "\n")))))

(defun kos-own-body-bounds ()
  "Return (BEG . END) for the entry at point's own body (excluding planning, drawers, and children)."
  (org-back-to-heading t)
  (let* ((beg (save-excursion (org-end-of-meta-data t) (point)))
         (sub-end (save-excursion (org-end-of-subtree t t) (point)))
         (child (save-excursion
                  (goto-char beg)
                  (if (re-search-forward org-heading-regexp sub-end t)
                      (line-beginning-position)
                    sub-end))))
    (cons beg child)))

(defun kos-own-body ()
  "Return body text of the entry at point, without planning, drawers, or children."
  (let ((b (kos-own-body-bounds)))
    (if (< (car b) (cdr b)) (buffer-substring-no-properties (car b) (cdr b)) "")))

(defun kos-priority-cookie ()
  "Return the priority cookie letter of the heading at point as a string, or nil."
  (let ((c (nth 3 (org-heading-components))))
    (and c (char-to-string c))))

(defun kos-outline-path (&optional title)
  "Return the outline path of the heading at point, ending in TITLE (default: its own title)."
  (mapconcat #'identity
             (append (org-get-outline-path) (list (or title (org-get-heading t t t t))))
             " > "))

(defun kos-benefit-p ()
  "Return non-nil unless the heading at point is tagged reference or event, locally or by inheritance."
  (let ((all-tags (org-get-tags)))
    (not (or (member "reference" all-tags) (member "event" all-tags)))))

(defun kos-dependencies ()
  "Return the non-blank :dependencies: value of the heading at point, or nil."
  (let ((dep (org-entry-get (point) "dependencies")))
    (and dep (not (string-empty-p (string-trim dep))) dep)))

(provide 'org-heading)
;;; org-heading.el ends here
