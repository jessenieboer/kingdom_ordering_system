;;; elpa-common.el --- shared ELPA setup and stale .elc recompilation -*- lexical-binding: t -*-
;; Loaded with emacs --load from query.sh and install-org-ql.sh.

(require 'package)

(defun kos-elpa-dir ()
  "Return the org-ql ELPA directory from KOS_ELPA or the default path."
  (expand-file-name (or (getenv "KOS_ELPA") "~/.local/share/kingdom-emacs/elpa")))

(defun kos-elpa-init ()
  "Initialize Emacs package loading from KOS_ELPA."
  (setq backtrace-on-error-noninteractive nil
        load-prefer-newer t
        package-user-dir (kos-elpa-dir))
  (package-initialize))

(defun kos-elpa-recompile-stale ()
  "Recompile writable byte-compiled .elc files under `package-user-dir' older than their .el source."
  (when (file-directory-p package-user-dir)
    (require 'bytecomp)
    (let ((byte-compile-verbose nil)
          (byte-compile-warnings nil))
      (dolist (elc (directory-files-recursively package-user-dir "[.]elc$"))
        (let ((el (substring elc 0 -1)))
          (when (and (file-writable-p elc)
                     (file-exists-p el)
                     (file-newer-than-file-p el elc))
            (condition-case nil (byte-compile-file el) (error nil))))))))

(provide 'elpa-common)
;;; elpa-common.el ends here
