---
name: install-org-ql
description: Installs Emacs and org-ql on the Grok Bot computer, which Query needs. Use during setup, or when a Query fails because Emacs or org-ql won't load.
---

# install-org-ql

Done when the load check succeeds, or you have told the ruler the install failed.

1. Load check:
   `emacs --batch -Q --eval "(progn (setq package-user-dir (expand-file-name \"~/.local/share/kingdom-emacs/elpa\")) (package-initialize) (require 'org-ql))"`
   Succeeds -> done.
2. Emacs missing -> `sudo apt-get update && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y emacs-nox`.
3. Install org-ql from MELPA:
   `emacs --batch -Q --eval "(progn (setq package-user-dir (expand-file-name \"~/.local/share/kingdom-emacs/elpa\")) (require 'package) (add-to-list 'package-archives '(\"melpa\" . \"https://melpa.org/packages/\") t) (package-initialize) (package-refresh-contents) (package-install 'org-ql))"`
4. Run the load check again.
