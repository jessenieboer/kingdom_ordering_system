#!/usr/bin/env bash
# Compact prioritization summary of one benefits file or a kingdom/region directory.
# Usage: prioritize-summary.sh [--all] FILE-OR-DIR
# A directory is searched recursively for *.org files, skipping inbox/ and *_archive files;
# *.org files with no headings are skipped silently.
# Considers only benefits that are not next actions: excludes headings with a todo state
# (TODO, DONE, ...), headings tagged reference or event (locally or by inheritance), and
# headings with :dependencies:.
# Prints tab-separated records in three sections:
#   == deadline    deadline<TAB>DOMAIN<TAB>DATE<TAB>COOKIE-or--<TAB>TITLE<TAB>OUTLINE-PATH
#                  benefits whose deadline is within the next 14 days (overdue included)
#   == ab          ab<TAB>DOMAIN<TAB>COOKIE<TAB>TITLE<TAB>OUTLINE-PATH
#                  current [#A]/[#B] benefits, grouped by domain
#   == c           c<TAB>DOMAIN<TAB>TITLE<TAB>OUTLINE-PATH
#                  [#C] benefits, grouped by domain
#   == unprioritized   unprioritized<TAB>DOMAIN<TAB>TITLE<TAB>OUTLINE-PATH
#                  benefits with no priority cookie, grouped by domain
# The c and unprioritized sections list only level-1 headings unless --all is given.
# DOMAIN is the benefits file's name without .org. A section with no records prints "(none)".
# Requires: bash 4.4+, emacs.
# Exit codes: 0 success, 1 missing path or Emacs error, 2 bad usage.
set -Eeuo pipefail
shopt -s inherit_errexit

# shellcheck source=lib/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib/common.sh"

usage() {
  printf '%s\n' "Usage: prioritize-summary.sh [--all] FILE-OR-DIR" >&2
  exit 2
}
all=
target=
for arg in "$@"; do
  case $arg in
    --all) all=1 ;;
    -h | --help) usage ;;
    --*) fail_usage "Unknown option: $arg" ;;
    *) [[ -z $target ]] || usage; target=$arg ;;
  esac
done
[[ -n $target ]] || usage
[[ -e $target ]] || fail "No such file or directory: ${target}"
require_emacs

files=()
if [[ -d $target ]]; then
  while IFS= read -r -d '' f; do
    files+=("$f")
  done < <(find "${target}" -type f -name '*.org' ! -name '.*' ! -name '*_archive' ! -path '*/inbox/*' -print0 | sort -z)
else
  require_readable_file "${target}"
  files=("${target}")
fi

kept=()
for f in "${files[@]}"; do
  if grep -qE '^\*+ ' "$f"; then
    kept+=("$f")
  fi
done

if [[ ${#kept[@]} -gt 0 ]]; then
  files_text=
  for f in "${kept[@]}"; do
    files_text+="$f"$'\n'
  done
  export KOS_PRI_FILES=${files_text} KOS_PRI_ALL=${all}
  out=$(emacs -Q --batch --load "${lib_dir}/org-heading.el" --eval '(progn
  (require (quote org))
  (kos-batch-init)
  (condition-case err
      (let ((files (split-string (or (getenv "KOS_PRI_FILES") "") "\n" t))
            (all (not (string-empty-p (or (getenv "KOS_PRI_ALL") ""))))
            (inhibit-message t)
            (today (time-to-days nil))
            deadlines abs cs unp)
        (dolist (file files)
          (with-current-buffer (find-file-noselect file)
            (unless (derived-mode-p (quote org-mode)) (org-mode))
            (let ((domain (file-name-sans-extension (file-name-nondirectory file))))
              (org-with-wide-buffer
               (goto-char (point-min))
               (while (re-search-forward org-heading-regexp nil t)
                 (org-back-to-heading t)
                 (let* ((title (org-get-heading t t t t))
                        (level (org-current-level))
                        (cookie (let ((c (nth 3 (org-heading-components)))) (and c (char-to-string c))))
                        (todo (org-get-todo-state))
                        (all-tags (org-get-tags))
                        (dep (org-entry-get (point) "dependencies"))
                        (path (mapconcat (function identity)
                                         (append (org-get-outline-path) (list title)) " > "))
                        (dl (org-entry-get (point) "DEADLINE")))
                   (when (and (not todo)
                              (not (member "reference" all-tags))
                              (not (member "event" all-tags))
                              (not (and dep (not (string-empty-p (string-trim dep))))))
                     (when dl
                       (let ((day (org-time-string-to-absolute dl)))
                         (when (<= (- day today) 14)
                           (push (format "deadline\t%s\t%s\t%s\t%s\t%s"
                                         domain (format-time-string "%Y-%m-%d" (org-time-string-to-time dl))
                                         (if cookie (concat "[#" cookie "]") "--") title path)
                                 deadlines))))
                     (cond
                      ((member cookie (quote ("A" "B")))
                       (push (format "ab\t%s\t[#%s]\t%s\t%s" domain cookie title path) abs))
                      ((or all (= level 1))
                       (if (equal cookie "C")
                           (push (format "c\t%s\t%s\t%s" domain title path) cs)
                         (push (format "unprioritized\t%s\t%s\t%s" domain title path) unp))))))
                 (goto-char (line-end-position)))))))
        (dolist (group (list deadlines abs cs unp))
          (dolist (line (nreverse group)) (princ (concat line "\n")))))
    (error (message "prioritize-summary: %s" (error-message-string err)) (kill-emacs 1))))')
  mapfile -t records <<< "$out"
else
  records=()
fi

print_section() {
  local name=$1 prefix=$2 line
  printf '== %s\n' "$name"
  local n=0
  for line in "${records[@]}"; do
    if [[ $line == "$prefix"$'\t'* ]]; then
      printf '%s\n' "$line"
      n=$((n + 1))
    fi
  done
  [[ $n -gt 0 ]] || printf '(none)\n'
}
print_section deadline deadline
print_section ab ab
print_section c c
print_section unprioritized unprioritized
