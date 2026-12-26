#!/usr/bin/env bash
# Replace the body of one named Org source block, preserving its indentation.
# Usage: replace-org-block.sh [--socket SOCKET|-s SOCKET] [--no-emacs] ORG-FILE BLOCK-NAME CONTENT-FILE
# The block is the line "#+name: BLOCK-NAME" (case-insensitive keyword) followed,
# after optional blank or keyword lines, by "#+begin_src ..." and its "#+end_src".
# CONTENT-FILE becomes the new body. Each non-empty content line is indented to
# match the "#+begin_src" line unless every non-empty content line already starts
# with that indentation. Prints "replaced<TAB>BLOCK-NAME<TAB>via=<emacs|disk>".
# Refuses (exit 1, no change) when BLOCK-NAME is missing or names more than one block,
# or when the block has no #+begin_src/#+end_src.
# Unless --no-emacs is given, and when an Emacs server is reachable, the file's
# buffer state is checked first: refuses (exit 1) if the buffer is modified or
# autosaved, or modtime=stale. An open-clean buffer is edited and saved through
# emacsclient; a file not open in Emacs is edited on disk. With --no-emacs, or
# when no Emacs server is reachable (and no --socket was named), edits on disk.
# Exit codes: 0 replaced, 1 refused, 2 usage or path error, 3 named socket unreachable,
# 4 Emacs edit failed.
set -Eeuo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/emacs-state.sh
source "$here/lib/emacs-state.sh"

usage() {
  printf '%s\n' "Usage: replace-org-block.sh [--socket SOCKET|-s SOCKET] [--no-emacs] ORG-FILE BLOCK-NAME CONTENT-FILE" >&2
}

socket=
socket_named=0
no_emacs=0
args=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --socket|-s)
      if [[ $# -lt 2 ]]; then usage; exit 2; fi
      socket=$2
      socket_named=1
      shift 2
      ;;
    --socket=*)
      socket=${1#--socket=}
      socket_named=1
      shift
      ;;
    --no-emacs)
      no_emacs=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      args+=("$@")
      break
      ;;
    -*)
      printf 'replace-org-block.sh: unknown option: %s\n' "$1" >&2
      usage
      exit 2
      ;;
    *)
      args+=("$1")
      shift
      ;;
  esac
done

if [[ ${#args[@]} -ne 3 ]]; then
  usage
  exit 2
fi
org=${args[0]}
block=${args[1]}
content=${args[2]}

if [[ ! -f $org ]]; then
  printf 'replace-org-block.sh: no such Org file: %s\n' "$org" >&2
  exit 2
fi
if [[ ! -f $content ]]; then
  printf 'replace-org-block.sh: no such content file: %s\n' "$content" >&2
  exit 2
fi
if [[ -z $block ]]; then
  printf '%s\n' "replace-org-block.sh: BLOCK-NAME is empty" >&2
  exit 2
fi
if ! command -v awk >/dev/null 2>&1; then
  printf '%s\n' "replace-org-block.sh: awk is required" >&2
  exit 2
fi

tmp=$(mktemp -d "${TMPDIR:-/tmp}/replace-org-block.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# Whether ORG-FILE ends with a newline (awk cannot tell). An empty file counts as ending.
org_final_nl=1
if [[ -s $org ]]; then
  # A trailing CR is a line ending too (read as a newline, as Python text mode does).
  if [[ $(tail -c 1 "$org" | wc -l) -eq 0 && -n $(tail -c 1 "$org" | tr -d '\r') ]]; then
    org_final_nl=0
  fi
fi

# Build the replacement text on disk copy first; nothing is written to ORG-FILE yet.
# Portable awk (mawk, gawk, nawk). Paths and the block name travel through the
# environment so backslashes in them are not reinterpreted.
set +e
ROB_ORG=$org ROB_BLOCK=$block ROB_CONTENT=$content ROB_OUT="$tmp/new" ROB_RANGE="$tmp/range" ROB_FINAL_NL=$org_final_nl awk '
function refuse(msg) {
  print "replace-org-block.sh: " msg > "/dev/stderr"
  exit 1
}
function chomp(s) {
  sub(/\r$/, "", s)
  return s
}
# Length of the "#+name:" prefix, leading blanks included, when S is a name line; else -1.
function name_prefix(s,    low) {
  low = tolower(chomp(s))
  if (match(low, /^[ \t\f\v]*#[+]name:/)) return RLENGTH
  return -1
}
function name_value(s,    p, v) {
  p = name_prefix(s)
  v = substr(chomp(s), p + 1)
  sub(/^[ \t\f\v\r]+/, "", v)
  sub(/[ \t\f\v\r]+$/, "", v)
  return v
}
# 1 when S is "#+begin_src" with a word boundary after src; sets begin_indent.
function is_begin(s,    low, rest) {
  low = tolower(s)
  if (!match(low, /^[ \t\f\v]*#[+]begin_src/)) return 0
  rest = substr(low, RLENGTH + 1, 1)
  if (rest != "" && rest ~ /[A-Za-z0-9_]/) return 0
  match(s, /^[ \t\f\v]*/)
  begin_indent = substr(s, 1, RLENGTH)
  return 1
}
function is_end(s,    low, rest) {
  low = tolower(s)
  if (!match(low, /^[ \t\f\v]*#[+]end_src/)) return 0
  rest = substr(low, RLENGTH + 1, 1)
  return (rest == "" || rest !~ /[A-Za-z0-9_]/)
}
function is_keyword(s) {
  return tolower(s) ~ /^[ \t\f\v]*#[+]/
}
# Append one awk record, applying universal-newline translation: a trailing CR
# (from CRLF) ends the line, and any remaining CR separates lines. Returns the new count.
function add_records(s, arr, count,    m, parts, k) {
  sub(/\r$/, "", s)
  m = split(s, parts, "\r")
  if (m == 0) { count++; arr[count] = ""; return count }
  for (k = 1; k <= m; k++) { count++; arr[count] = parts[k] }
  return count
}
function is_blank(s) {
  return chomp(s) ~ /^[ \t\f\v\r]*$/
}
BEGIN {
  org = ENVIRON["ROB_ORG"]; want = ENVIRON["ROB_BLOCK"]; content = ENVIRON["ROB_CONTENT"]
  out_path = ENVIRON["ROB_OUT"]; range_path = ENVIRON["ROB_RANGE"]
  final_nl = ENVIRON["ROB_FINAL_NL"]

  n = 0
  while ((getline line < org) > 0) n = add_records(line, L, n)
  close(org)

  hits = 0
  for (i = 1; i <= n; i++) {
    if (name_prefix(L[i]) >= 0 && name_value(L[i]) == want) { hits++; hit = i }
  }
  if (hits == 0) refuse("block not found: " want)
  if (hits > 1) refuse("block name is not unique (" hits " matches): " want)

  begin = 0
  i = hit + 1
  while (i <= n) {
    if (is_begin(L[i])) { begin = i; indent = begin_indent; break }
    if (is_blank(L[i]) || is_keyword(L[i])) {
      if (name_prefix(L[i]) >= 0) break
      i++
      continue
    }
    break
  }
  if (!begin) refuse("no #+begin_src follows #+name: " want)

  end = 0
  for (j = begin + 1; j <= n; j++) {
    if (is_end(L[j])) { end = j; break }
    if (is_begin(L[j])) break
  }
  if (!end) refuse("no #+end_src for block: " want)

  nl = (L[begin] ~ /\r$/) ? "\r\n" : "\n"

  nb = 0
  while ((getline bline < content) > 0) nb = add_records(bline, B, nb)
  close(content)

  if (indent != "") {
    all_indented = 1
    for (k = 1; k <= nb; k++) {
      if (!is_blank(B[k]) && index(B[k], indent) != 1) { all_indented = 0; break }
    }
    if (!all_indented) {
      for (k = 1; k <= nb; k++) if (!is_blank(B[k])) B[k] = indent B[k]
    }
  }

  for (i = 1; i <= begin; i++) printf "%s\n", L[i] > out_path
  for (k = 1; k <= nb; k++) printf "%s%s", B[k], nl > out_path
  for (i = end; i <= n; i++) {
    if (i < n || final_nl == 1) printf "%s\n", L[i] > out_path
    else printf "%s", L[i] > out_path
  }
  close(out_path)
  printf "%d %d %d\n", begin + 1, end - begin - 1, nb > range_path
  close(range_path)
  exit 0
}
' /dev/null
rc=$?
set -e
if [[ $rc -ne 0 ]]; then
  exit "$rc"
fi

via=disk
if [[ $no_emacs -eq 0 ]] && command -v emacsclient >/dev/null 2>&1; then
  if emacs_server_alive "$socket"; then
    abs=$(emacs_abs_path "$org")
    if ! state_line=$(emacs_buffer_state "$socket" "$abs"); then
      printf 'replace-org-block.sh: could not read Emacs buffer state for %s\n' "$org" >&2
      exit 4
    fi
    state=${state_line%%$'\t'*}
    mod=${state_line#*$'\t'}
    if [[ $state == modified || $state == autosaved ]]; then
      printf 'replace-org-block.sh: refused: %s is %s in Emacs; no change\n' "$org" "$state" >&2
      exit 1
    fi
    if [[ $mod == stale ]]; then
      printf 'replace-org-block.sh: refused: %s changed on disk since Emacs read it (modtime=stale); no change\n' "$org" >&2
      exit 1
    fi
    if [[ $state == open-clean ]]; then
      via=emacs
    fi
  elif [[ $socket_named -eq 1 ]]; then
    printf 'replace-org-block.sh: no Emacs server reachable on socket %s\n' "$socket" >&2
    exit 3
  fi
elif [[ $no_emacs -eq 0 && $socket_named -eq 1 ]]; then
  printf '%s\n' "replace-org-block.sh: emacsclient is not installed" >&2
  exit 3
fi

if [[ $via == emacs ]]; then
  read -r body_start old_count new_count <"$tmp/range"
  abs=$(emacs_abs_path "$org")
  lit=$(emacs_lisp_string "$abs")
  newlit=$(emacs_lisp_string "$tmp/new")
  emacs_args=(-n)
  if [[ -n $socket ]]; then emacs_args+=(-s "$socket"); fi
  # Re-check state inside Emacs, then replace the whole buffer text from the
  # prepared file only if the buffer is still unmodified and current.
  if ! out=$(timeout 30 emacsclient "${emacs_args[@]}" --eval "(let ((buf (find-buffer-visiting $lit)))
      (cond
       ((not buf) \"gone\")
       ((buffer-modified-p buf) \"modified\")
       ((not (verify-visited-file-modtime buf)) \"stale\")
       (t (with-current-buffer buf
            (let ((coding buffer-file-coding-system))
              (erase-buffer)
              (let ((coding-system-for-read 'utf-8-unix))
                (insert-file-contents $newlit))
              (set-buffer-file-coding-system coding)
              (save-buffer)
              \"saved\")))))" 2>&1); then
    printf 'replace-org-block.sh: emacsclient edit failed: %s\n' "$out" >&2
    exit 4
  fi
  case $out in
    '"saved"')
      ;;
    '"gone"')
      via=disk
      ;;
    *)
      printf 'replace-org-block.sh: refused: buffer changed during edit (%s); no change\n' "$out" >&2
      exit 1
      ;;
  esac
  : "$body_start" "$old_count" "$new_count"
fi

if [[ $via == disk ]]; then
  cat "$tmp/new" >"$org"
fi

printf 'replaced\t%s\tvia=%s\n' "$block" "$via"
