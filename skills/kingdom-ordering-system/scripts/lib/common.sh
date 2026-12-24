# shellcheck shell=bash
# Shared bash helpers for the kingdom-ordering-system scripts.
# Not executable; source it, do not run it.
prog=$(basename "$0" .sh)
# shellcheck disable=SC2034 # read by sourcing scripts
lib_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

fail() { printf '%s\n' "${prog}: $1" >&2; exit "${2:-1}"; }
fail_usage() { fail "$1" 2; }
require_emacs() { command -v emacs > /dev/null 2>&1 || fail "emacs is not installed"; }
require_file() { [[ -f $1 ]] || fail "No such file: $1"; }
require_readable_file() { require_file "$1"; [[ -r $1 ]] || fail "Cannot read: $1"; }
