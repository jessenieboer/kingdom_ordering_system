#!/usr/bin/env bash
# Rename one org heading by exact title (no stars, todo state, or tags).
# Usage: rename-heading.sh FILE TITLE NEW-TITLE
# Replaces the heading's title in place with NEW-TITLE, keeping level, todo state, priority cookie,
# tags, COMMENT keyword, planning line, :PROPERTIES:, body, and children unchanged.
# Rejects NEW-TITLE if another heading in FILE already uses it, and re-attaches detached :PROPERTIES:.
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing file or Emacs error (no or duplicate heading, invalid value), 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

if [[ $# -ne 3 ]]; then
  printf '%s\n' "Usage: rename-heading.sh FILE TITLE NEW-TITLE" >&2
  exit 2
fi
file=$1 title=$2 value=$3
require_emacs
require_file "${file}"
export KOS_SET_FILE=${file} KOS_SET_TITLE=${title} KOS_SET_VALUE=${value}
emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let ((file (getenv "KOS_SET_FILE"))
            (title (getenv "KOS_SET_TITLE"))
            (value (getenv "KOS_SET_VALUE"))
            (inhibit-message t))
        (find-file file)
        (org-mode)
        (goto-char (kos-find-heading title))
        (org-back-to-heading t)
        (kos-rename-heading value t)
        (save-buffer))
    (error (message "rename-heading: %s" (error-message-string err)) (kill-emacs 1))))'
