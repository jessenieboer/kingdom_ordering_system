# shellcheck shell=bash
# Shared Emacs server helpers for emacs-buffer-state.sh and replace-org-block.sh.
# Sourced, not executed.

emacs_client_args() {
  # Sets emacs_args to the emacsclient options for SOCKET (may be empty).
  local socket=$1
  emacs_args=(-n)
  if [[ -n $socket ]]; then
    emacs_args+=(-s "$socket")
  fi
}

emacs_server_alive() {
  local socket=$1
  local emacs_args
  emacs_client_args "$socket"
  timeout 10 emacsclient "${emacs_args[@]}" --eval t >/dev/null 2>&1
}

emacs_abs_path() {
  local f=$1 dir
  if [[ $f == /* ]]; then
    dir=$(dirname "$f")
    if [[ -d $dir ]]; then
      printf '%s/%s\n' "$(cd "$dir" && pwd -P)" "$(basename "$f")"
    else
      printf '%s\n' "$f"
    fi
  else
    dir=$(dirname "$f")
    printf '%s/%s\n' "$(cd "$dir" && pwd -P)" "$(basename "$f")"
  fi
}

emacs_lisp_string() {
  # Print $1 as an Emacs Lisp string literal.
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  printf '"%s"' "$s"
}

emacs_buffer_state() {
  # Print "<state><TAB><ok|stale|na>" for the absolute path $2 on socket $1.
  local socket=$1 abs=$2 lit out
  local emacs_args
  emacs_client_args "$socket"
  lit=$(emacs_lisp_string "$abs")
  out=$(timeout 20 emacsclient "${emacs_args[@]}" --eval "(let* ((f $lit)
         (buf (find-buffer-visiting f)))
    (if (not buf)
        \"not-open\tna\"
      (let* ((autosave (buffer-local-value 'buffer-auto-save-file-name buf))
             (visited (buffer-file-name buf))
             (autosaved (or (with-current-buffer buf (recent-auto-save-p))
                            (and autosave (file-exists-p autosave) visited
                                 (file-exists-p visited)
                                 (file-newer-than-file-p autosave visited))))
             (state (cond ((not (buffer-modified-p buf)) \"open-clean\")
                          (autosaved \"autosaved\")
                          (t \"modified\")))
             (mod (if (verify-visited-file-modtime buf) \"ok\" \"stale\")))
        (concat state \"\t\" mod))))" 2>/dev/null) || return 1
  # emacsclient prints the Lisp string with quotes and escapes.
  out=${out#\"}
  out=${out%\"}
  out=${out//\\t/$'\t'}
  case $out in
    not-open$'\t'na|open-clean$'\t'ok|open-clean$'\t'stale|modified$'\t'ok|modified$'\t'stale|autosaved$'\t'ok|autosaved$'\t'stale)
      printf '%s\n' "$out"
      ;;
    *)
      return 1
      ;;
  esac
}
