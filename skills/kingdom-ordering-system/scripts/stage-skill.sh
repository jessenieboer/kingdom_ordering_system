#!/usr/bin/env bash
# Stage a skill folder for UpdateSkill, then restore its auxiliary files.
# Usage: stage-skill.sh stage SOURCE-DIR SKILL-ID
#        stage-skill.sh restore SKILL-ID [WORKFLOWS-DIR]
# stage: copy SOURCE-DIR to /workspace/.skill-staging/SKILL-ID (replacing an earlier staging
#   of the same id), write the SKILL.md body (everything after the closing frontmatter ---,
#   minus at most one leading blank line) to /workspace/.skill-staging/SKILL-ID.body.md, and print:
#     STAGING_DIR=...
#     BODY_FILE=...
#     AUX_COUNT=...        (files under the staging dir other than its top-level SKILL.md)
#     NAME=...
#     DESCRIPTION=...      (quotes removed; a multi-line value is joined into one line)
#   Frontmatter name/description may be unquoted, single- or double-quoted, plain multi-line,
#   or a block scalar (| or >, with optional chomping and indentation indicators).
# restore: copy every file except the top-level SKILL.md from the staging dir into
#   WORKFLOWS-DIR/SKILL-ID (default WORKFLOWS-DIR: /home/box/agent-data/workflows), keeping
#   relative paths and permission bits, remove the staging dir and body file, and print
#   "restored<TAB>N<TAB>WORKFLOWS-DIR/SKILL-ID".
# SKILL-ID matches [A-Za-z0-9][A-Za-z0-9._-]* (no slashes, so it stays inside the staging root).
# Env: KOS_SKILL_STAGING_ROOT (default /workspace/.skill-staging).
# Requires: bash 4.4+, awk.
# Exit codes: 0 success, 1 missing staging or copy error, 2 bad usage, invalid SKILL-ID,
#   missing SOURCE-DIR or SKILL.md, or missing/unterminated frontmatter.
set -Eeuo pipefail
shopt -s inherit_errexit

staging_root=${KOS_SKILL_STAGING_ROOT:-/workspace/.skill-staging}
default_workflows=/home/box/agent-data/workflows
usage='Usage: stage-skill.sh stage SOURCE-DIR SKILL-ID | stage-skill.sh restore SKILL-ID [WORKFLOWS-DIR]'

die() { printf 'stage-skill: %s\n' "$1" >&2; exit "${2:-1}"; }
usage_error() { printf 'stage-skill: %s\n%s\n' "$1" "${usage}" >&2; exit 2; }

check_id() {
  [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || usage_error "invalid skill id: $1"
}

# parse_skill FILE BODY-OUT: validate frontmatter, write the body to BODY-OUT,
# and set fm_name and fm_description.
parse_skill() {
  local file=$1 body_out=$2 meta rc=0
  meta=$(mktemp)
  awk -v meta="${meta}" -v body="${body_out}" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function unquote(s,   q, n, out, i, c) {
      s = trim(s)
      n = length(s)
      if (n >= 2) {
        q = substr(s, 1, 1)
        if ((q == "\"" || q == "\047") && substr(s, n, 1) == q) {
          s = substr(s, 2, n - 2)
          if (q == "\047") { gsub(/\047\047/, "\047", s); return s }
          out = ""
          for (i = 1; i <= length(s); i++) {
            c = substr(s, i, 1)
            if (c == "\\" && i < length(s)) {
              i++
              c = substr(s, i, 1)
              if (c == "n") c = " "
              else if (c == "t") c = " "
            }
            out = out c
          }
          return out
        }
      }
      sub(/[ \t]+#.*$/, "", s)
      return s
    }
    function finish(   i, ind, line, block, folded, text, prevblank, started) {
      if (cur == "") return
      if (style ~ /^[|>]/) {
        folded = (substr(style, 1, 1) == ">")
        ind = 0
        for (i = 1; i <= ncont; i++) {
          if (cont[i] ~ /[^ \t]/) {
            match(cont[i], /^ */)
            if (ind == 0 || RLENGTH < ind) ind = RLENGTH
          }
        }
        text = ""; prevblank = 0; started = 0
        for (i = 1; i <= ncont; i++) {
          line = substr(cont[i], ind + 1)
          sub(/[ \t\r]+$/, "", line)
          if (line == "") {
            if (started) { if (folded) text = text "\n"; else text = text "\n" }
            continue
          }
          if (!started) { text = line; started = 1 }
          else if (folded) text = text (substr(text, length(text)) == "\n" ? "" : " ") line
          else text = text "\n" line
        }
        value[cur] = text
      } else {
        text = scalar
        for (i = 1; i <= ncont; i++) {
          line = trim(cont[i])
          if (line != "") text = (text == "" ? line : text " " line)
        }
        value[cur] = unquote(text)
      }
      cur = ""
    }
    { sub(/\r$/, "") }
    NR == 1 { sub(/^\357\273\277/, "") }
    NR == 1 {
      if ($0 !~ /^---[ \t]*$/) { bad = "missing"; exit 2 }
      in_fm = 1
      next
    }
    in_fm && $0 ~ /^(---|\.\.\.)[ \t]*$/ { finish(); in_fm = 0; closed = 1; body_started = 0; next }
    in_fm {
      if ($0 ~ /^[A-Za-z0-9_-]+:([ \t]|$)/) {
        finish()
        key = $0; sub(/:.*$/, "", key)
        rest = $0; sub(/^[A-Za-z0-9_-]+:[ \t]*/, "", rest)
        if (key == "name" || key == "description") {
          cur = key; ncont = 0
          if (trim(rest) ~ /^[|>][0-9+-]*[ \t]*(#.*)?$/) { style = trim(rest); sub(/[ \t]*#.*$/, "", style); scalar = "" }
          else { style = ""; scalar = rest }
        }
        next
      }
      if (cur != "" && ($0 ~ /^[ \t]/ || $0 ~ /^[ \t]*$/)) { cont[++ncont] = $0; next }
      finish()
      next
    }
    closed {
      if (!body_started && $0 ~ /^[ \t]*$/) { body_started = 1; next }
      body_started = 1
      print > body
    }
    END {
      if (bad == "missing") exit 2
      if (!closed) { bad = "unterminated"; exit 2 }
      finish()
      printf "%s\n", value["name"] > meta
      printf "%s\n", value["description"] > meta
    }
  ' "${file}" || rc=$?
  if [[ ${rc} -ne 0 ]]; then
    rm -f "${meta}" "${body_out}"
    if [[ ${rc} -eq 2 ]]; then
      if [[ $(head -n 1 "${file}" | sed 's/\r$//') =~ ^---[[:space:]]*$ ]]; then
        usage_error "unterminated frontmatter in ${file}"
      fi
      usage_error "missing frontmatter in ${file}"
    fi
    die "cannot parse ${file}" "${rc}"
  fi
  [[ -e ${body_out} ]] || : > "${body_out}"
  fm_name=$(sed -n 1p "${meta}" | tr '\t' ' ')
  fm_description=$(awk 'NR > 1 { gsub(/[\t\n]/, " "); printf "%s%s", (NR > 2 ? " " : ""), $0 }' "${meta}")
  rm -f "${meta}"
}

count_aux() {
  find "$1" \( -type f -o -type l \) ! -path "$1/SKILL.md" -print0 | tr -cd '\0' | wc -c | tr -d ' '
}

cmd_stage() {
  [[ $# -eq 2 ]] || usage_error "stage takes SOURCE-DIR and SKILL-ID"
  local src=$1 id=$2 staging body tmp_body aux
  check_id "${id}"
  [[ -d ${src} ]] || usage_error "no such source directory: ${src}"
  [[ -f ${src}/SKILL.md ]] || usage_error "missing SKILL.md in ${src}"
  src=$(cd "${src}" && pwd -P)
  staging=${staging_root}/${id}
  body=${staging_root}/${id}.body.md
  [[ ${src} != "${staging}" ]] || usage_error "SOURCE-DIR is the staging directory itself"
  mkdir -p "${staging_root}"
  tmp_body=$(mktemp "${staging_root}/.${id}.body.XXXXXX")
  parse_skill "${src}/SKILL.md" "${tmp_body}"
  rm -rf "${staging}"
  mkdir -p "${staging}"
  cp -a "${src}/." "${staging}/"
  chmod 644 "${tmp_body}"
  mv -f "${tmp_body}" "${body}"
  aux=$(count_aux "${staging}")
  printf 'STAGING_DIR=%s\nBODY_FILE=%s\nAUX_COUNT=%s\nNAME=%s\nDESCRIPTION=%s\n' \
    "${staging}" "${body}" "${aux}" "${fm_name}" "${fm_description}"
}

cmd_restore() {
  [[ $# -ge 1 && $# -le 2 ]] || usage_error "restore takes SKILL-ID and optional WORKFLOWS-DIR"
  local id=$1 workflows=${2:-${default_workflows}} staging body dest n=0 f rel
  check_id "${id}"
  staging=${staging_root}/${id}
  body=${staging_root}/${id}.body.md
  [[ -d ${staging} ]] || die "no staged skill: ${staging}"
  [[ -d ${workflows} ]] || die "no such workflows directory: ${workflows}"
  workflows=$(cd "${workflows}" && pwd -P)
  dest=${workflows}/${id}
  mkdir -p "${dest}"
  while IFS= read -r -d '' rel; do
    f=${staging}/${rel}
    mkdir -p "${dest}/$(dirname "${rel}")"
    cp -a "${f}" "${dest}/${rel}"
    n=$((n + 1))
  done < <(cd "${staging}" && find . \( -type f -o -type l \) ! -path ./SKILL.md -printf '%P\0' | sort -z)
  rm -rf "${staging}"
  rm -f "${body}"
  printf 'restored\t%d\t%s\n' "${n}" "${dest}"
}

[[ $# -ge 1 ]] || usage_error "missing command"
case $1 in
  stage) shift; cmd_stage "$@" ;;
  restore) shift; cmd_restore "$@" ;;
  -h|--help) printf '%s\n' "${usage}" ;;
  *) usage_error "unknown command: $1" ;;
esac
