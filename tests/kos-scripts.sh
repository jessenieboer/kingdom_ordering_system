#!/usr/bin/env bash
# Regression smoke tests for skills/kingdom-ordering-system/scripts/.
# Runs entirely inside a temporary directory and never touches live KOS data.
set -Eeuo pipefail
shopt -s inherit_errexit

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
scripts="${repo_root}/skills/kingdom-ordering-system/scripts"
work=$(mktemp -d)
trap 'rm -rf -- "${work}"' EXIT

pass=0
fail=0

ok() {
  pass=$((pass + 1))
  printf 'PASS: %s\n' "$1"
}

bad() {
  fail=$((fail + 1))
  printf 'FAIL: %s\n' "$1" >&2
}

assert_eq() {
  local name=$1 got=$2 exp=$3
  if [[ ${got} == "${exp}" ]]; then ok "${name}"; else bad "${name} (got: '${got}', exp: '${exp}')"; fi
}

assert_contains() {
  local name=$1 file=$2 needle=$3
  if grep -Fq -- "${needle}" "${file}"; then ok "${name}"; else bad "${name} (missing '${needle}' in ${file})"; fi
}

assert_not_contains() {
  local name=$1 file=$2 needle=$3
  if ! grep -Fq -- "${needle}" "${file}"; then ok "${name}"; else bad "${name} (unexpected '${needle}' in ${file})"; fi
}

assert_rc() {
  local name=$1 exp=$2
  shift 2
  local rc=0
  "$@" > /dev/null 2>&1 || rc=$?
  assert_eq "${name}" "${rc}" "${exp}"
}

# --- 1. create-kos-root.sh ---
kr="${work}/kos"
out=$("${scripts}/create-kos-root.sh" "${kr}")
assert_eq "create-kos-root output" "${out}" "kos-root ready: ${kr}"
[[ -d "${kr}/inbox" && -f "${kr}/charter.txt" && -f "${kr}/inbox/captures.org" ]] && ok "create-kos-root layout" || bad "create-kos-root layout"

# --- 2. domain.sh ---
"${scripts}/domain.sh" create "${kr}" Alpha > /dev/null
"${scripts}/domain.sh" create "${kr}" Alpha/Sub > /dev/null
"${scripts}/domain.sh" create "${kr}" Beta > /dev/null
[[ -f "${kr}/Alpha/WORKERS.md" && ! -e "${kr}/Alpha/Sub/WORKERS.md" ]] && ok "domain create WORKERS.md rule" || bad "domain create WORKERS.md rule"
assert_rc "domain create rejects missing parent" 1 "${scripts}/domain.sh" create "${kr}" Missing/Child

tree=$("${scripts}/domain.sh" show "${kr}")
exp_tree=$'Alpha\n  Sub\nBeta'
assert_eq "domain show hierarchy" "${tree}" "${exp_tree}"

cat > "${kr}/Beta/WORKERS.md" <<'EOF'
## alice
profile a

## bob
profile b
EOF
cat > "${kr}/Alpha/WORKERS.md" <<'EOF'
## alice
existing alice
EOF
"${scripts}/domain.sh" move "${kr}" Beta Alpha > /dev/null
[[ -d "${kr}/Alpha/Beta" && ! -e "${kr}/Alpha/Beta/WORKERS.md" ]] && ok "domain move kingdom->region" || bad "domain move kingdom->region"
assert_contains "domain move merged worker bob" "${kr}/Alpha/WORKERS.md" "## bob"
assert_eq "domain move deduped worker alice" "$(grep -c '^## alice$' "${kr}/Alpha/WORKERS.md")" "1"
assert_rc "domain move rejects self-nest" 1 "${scripts}/domain.sh" move "${kr}" Alpha Alpha/Sub

"${scripts}/domain.sh" move "${kr}" Alpha/Sub . > /dev/null
[[ -d "${kr}/Sub" && -f "${kr}/Sub/WORKERS.md" ]] && ok "domain move region->kingdom" || bad "domain move region->kingdom"

printf '* Archived item\n' > "${kr}/Alpha/Beta/Beta.org_archive"
"${scripts}/domain.sh" append-archive "${kr}" Alpha/Beta Alpha > /dev/null
assert_contains "domain append-archive" "${kr}/Alpha/Alpha.org_archive" "* Archived item"

"${scripts}/domain.sh" rename "${kr}" Alpha/Beta Gamma > /dev/null
[[ -d "${kr}/Alpha/Gamma" && -f "${kr}/Alpha/Gamma/Gamma.org" && -f "${kr}/Alpha/Gamma/Gamma.org_archive" ]] && ok "domain rename" || bad "domain rename"

printf '## carol\nprofile c\n' > "${work}/extra-workers.md"
"${scripts}/domain.sh" merge-workers "${work}/extra-workers.md" "${kr}/Alpha/WORKERS.md"
assert_contains "domain merge-workers" "${kr}/Alpha/WORKERS.md" "## carol"

ret1=$("${scripts}/domain.sh" retire "${kr}" Alpha/Gamma)
[[ -d "${ret1}" && ! -e "${kr}/Alpha/Gamma" ]] && ok "domain retire" || bad "domain retire"
"${scripts}/domain.sh" create "${kr}" Alpha/Gamma > /dev/null
ret2=$("${scripts}/domain.sh" retire "${kr}" Alpha/Gamma)
[[ ${ret2} == "${kr}-retired/Gamma.2" ]] && ok "domain retire collision suffix" || bad "domain retire collision suffix (${ret2})"

# --- 3. add-heading.sh ---
f="${kr}/Alpha/Alpha.org"
id1=$("${scripts}/add-heading.sh" "${f}" "Parent Goal" --priority B --body "Goal body" --id)
[[ -n ${id1} ]] && ok "add-heading --id printed" || bad "add-heading --id printed"
"${scripts}/add-heading.sh" "${f}" "Child Task" --parent "Parent Goal" --todo TODO --tag @home --tag "#alice" > /dev/null
assert_contains "add-heading child" "${f}" "** TODO Child Task"
assert_rc "add-heading rejects duplicate" 1 "${scripts}/add-heading.sh" "${f}" "Child Task"

# --- 4. set-heading.sh ---
"${scripts}/set-heading.sh" priority "${f}" "Child Task" "[#A]"
assert_contains "set-heading priority" "${f}" "** TODO [#A] Child Task"
"${scripts}/set-heading.sh" priority "${f}" "Child Task" none
assert_not_contains "set-heading priority none" "${f}" "[#A]"

"${scripts}/set-heading.sh" tag "${f}" "Child Task" @errand "#bob"
assert_contains "set-heading tag add" "${f}" ":@errand:"
"${scripts}/set-heading.sh" tag "${f}" "Child Task" --remove @errand
assert_not_contains "set-heading tag remove" "${f}" ":@errand:"
assert_rc "set-heading tag invalid" 1 "${scripts}/set-heading.sh" tag "${f}" "Child Task" "bad tag"

id2=$("${scripts}/set-heading.sh" property "${f}" "Child Task" --ensure-id)
[[ -n ${id2} ]] && ok "set-heading property --ensure-id" || bad "set-heading property --ensure-id"
"${scripts}/set-heading.sh" property "${f}" "Child Task" note "hello" > /dev/null
grep -Eq "^:note:[[:space:]]+hello$" "${f}" && ok "set-heading property set" || bad "set-heading property set"
"${scripts}/set-heading.sh" property "${f}" "Child Task" --add dependencies "${id1}" > /dev/null
assert_contains "set-heading property --add dependencies" "${f}" ":dependencies: ${id1}"
assert_not_contains "set-heading property strips #alice" "${f}" "#alice"
assert_not_contains "set-heading property strips #bob" "${f}" "#bob"
"${scripts}/set-heading.sh" property "${f}" "Child Task" --remove dependencies "${id1}" > /dev/null
assert_not_contains "set-heading property --remove empties" "${f}" ":dependencies:"
"${scripts}/set-heading.sh" property "${f}" "Child Task" --delete note > /dev/null
assert_not_contains "set-heading property --delete" "${f}" ":note:"

"${scripts}/set-heading.sh" date "${f}" "Child Task" scheduled 2026-12-30 09:00 +1w -2d
assert_contains "set-heading date scheduled" "${f}" "SCHEDULED: <2026-12-30 Wed 09:00 +1w -2d>"
"${scripts}/set-heading.sh" date "${f}" "Child Task" deadline 2026-12-31
assert_contains "set-heading date deadline" "${f}" "DEADLINE: <2026-12-31 Thu>"
"${scripts}/set-heading.sh" date "${f}" "Child Task" timestamp 2027-01-05 10:00 --to 2027-01-06 12:00
assert_contains "set-heading date range" "${f}" "<2027-01-05 Tue 10:00>--<2027-01-06 Wed 12:00>"
"${scripts}/set-heading.sh" date "${f}" "Child Task" timestamp 2027-01-07 09:00 --to 2027-01-07 11:00
assert_contains "set-heading same-day range collapse" "${f}" "<2027-01-07 Thu 09:00-11:00>"
assert_rc "set-heading date invalid calendar date" 2 "${scripts}/set-heading.sh" date "${f}" "Child Task" scheduled 2026-02-30
assert_rc "set-heading date rejects --to on deadline" 2 "${scripts}/set-heading.sh" date "${f}" "Child Task" deadline 2026-12-30 --to 2026-12-31

# Test todo DONE/none/invalid on a non-repeating heading (repeating tasks reset to TODO on DONE in Org)
"${scripts}/add-heading.sh" "${f}" "Todo Check" --parent "Parent Goal" --todo TODO > /dev/null
"${scripts}/set-heading.sh" todo "${f}" "Todo Check" DONE
assert_contains "set-heading todo DONE" "${f}" "** DONE Todo Check"
"${scripts}/set-heading.sh" todo "${f}" "Todo Check" none
assert_contains "set-heading todo none" "${f}" "** Todo Check"
assert_rc "set-heading todo invalid" 1 "${scripts}/set-heading.sh" todo "${f}" "Todo Check" BOGUS

# --- 5. rename-heading.sh (including COMMENT + detached properties + dup reject) ---
cat >> "${f}" <<'EOF'

* COMMENT Old Commented

:PROPERTIES:
:CUSTOM: keepme
:END:
body text
EOF
"${scripts}/rename-heading.sh" "${f}" "Old Commented" "New Commented"
assert_contains "rename-heading preserves COMMENT" "${f}" "* COMMENT New Commented"
assert_contains "rename-heading keeps property" "${f}" ":CUSTOM: keepme"
assert_rc "rename-heading rejects duplicate" 1 "${scripts}/rename-heading.sh" "${f}" "New Commented" "Parent Goal"
"${scripts}/rename-heading.sh" "${f}" "New Commented" "New Commented"
ok "rename-heading no-op same title"

# --- 6. refile-heading.sh & 7. archive-heading.sh ---
"${scripts}/add-heading.sh" "${f}" "Mover" > /dev/null
"${scripts}/refile-heading.sh" "${f}" "Mover" "${kr}/Sub/Sub.org"
assert_contains "refile-heading moved" "${kr}/Sub/Sub.org" "* Mover"
assert_not_contains "refile-heading removed from src" "${f}" "* Mover"
assert_rc "refile-heading rejects self-nest" 1 "${scripts}/refile-heading.sh" "${f}" "Parent Goal" "${f}" "Child Task"

"${scripts}/archive-heading.sh" "${kr}/Sub/Sub.org" "Mover"
assert_contains "archive-heading moved to archive" "${kr}/Sub/Sub.org_archive" "Mover"
assert_not_contains "archive-heading removed from src" "${kr}/Sub/Sub.org" "* Mover"

# --- 8. captures.sh ---
cap="${kr}/inbox/captures.org"
printf 'Body line 1\n* not a heading\n' > "${work}/capbody.txt"
"${scripts}/captures.sh" append "${cap}" "Cap One" "email" --body-file "${work}/capbody.txt" > /dev/null
assert_contains "captures append comma-escapes heading line" "${cap}" ",* not a heading"
"${scripts}/captures.sh" append "${cap}" --batch - <<'EOF' > /dev/null
{"heading":"Cap Two","source":"note","body":"Second body"}
{"heading":"Cap Four","source":"note","body":"Inline me"}
{"heading":"Cap Five","source":"note","body":"Archive me"}
{"heading":"Cap Five","source":"note","body":"Duplicate title skip"}
EOF
cat >> "${cap}" <<'EOF'

* COMMENT Cap Three
:PROPERTIES:
:SOURCE: note
:END:
Commented capture
EOF
assert_rc "captures append rejects empty heading" 2 "${scripts}/captures.sh" append "${cap}" "   " "email"

lst=$("${scripts}/captures.sh" list "${cap}" --preview-chars 40)
printf '%s\n' "${lst}" > "${work}/list.out"
assert_contains "captures list footer duplicate count" "${work}/list.out" "duplicate titles: 1 (Cap Five)"
assert_contains "captures list marks duplicate" "${work}/list.out" "[DUPLICATE]"
lst_page=$("${scripts}/captures.sh" list "${cap}" --from 2 --limit 2)
assert_eq "captures list paging row count" "$(printf '%s\n' "${lst_page}" | grep -c -v '^#')" "2"

# Dry run leaves file untouched
before_sum=$(sha256sum < "${cap}")
plan_dry="${work}/plan-dry.jsonl"
cat > "${plan_dry}" <<EOF
{"index":1,"title":"Cap One","action":"refile","target_file":"${f}","target_heading":"Parent Goal","tags":["reference"],"date":{"type":"scheduled","date":"2027-02-01"}}
{"index":3,"title":"Cap Four","action":"inline_note","target_file":"${f}","target_heading":"Parent Goal"}
{"index":4,"title":"Cap Five","action":"archive"}
{"index":5,"title":"Cap Five","action":"skip"}
{"index":6,"title":"Cap Three","action":"refile","target_file":"${f}","new_title":"Renamed Comment Cap"}
EOF
dry_out=$("${scripts}/captures.sh" apply "${cap}" "${plan_dry}" --dry-run)
after_sum=$(sha256sum < "${cap}")
assert_eq "captures apply dry-run leaves file unchanged" "${before_sum}" "${after_sum}"
printf '%s\n' "${dry_out}" | grep -Fq "dry-run: yes" && ok "captures apply dry-run header" || bad "captures apply dry-run header"

# Duplicate-title rejection on refile + new_title
plan_dup="${work}/plan-dup.jsonl"
cat > "${plan_dup}" <<EOF
{"index":2,"title":"Cap Two","action":"refile","target_file":"${f}","new_title":"Parent Goal"}
EOF
assert_rc "captures apply rejects refile+new_title dup" 1 "${scripts}/captures.sh" apply "${cap}" "${plan_dup}"
assert_eq "captures apply dup failure leaves file unchanged" "$(sha256sum < "${cap}")" "${before_sum}"

# Stale title assertion failure
plan_stale="${work}/plan-stale.jsonl"
printf '{"index":1,"title":"Wrong Title","action":"archive"}\n' > "${plan_stale}"
assert_rc "captures apply rejects stale title" 1 "${scripts}/captures.sh" apply "${cap}" "${plan_stale}"

# Real apply
"${scripts}/captures.sh" apply "${cap}" "${plan_dry}" > "${work}/apply.out"
assert_contains "captures apply summary remaining" "${work}/apply.out" "remaining_captures: 2"
assert_contains "captures apply refiled Cap One" "${f}" "** Cap One"
assert_contains "captures apply refiled tag" "${f}" ":reference:"
assert_contains "captures apply refiled date" "${f}" "SCHEDULED: <2027-02-01 Mon>"
assert_contains "captures apply preserves COMMENT on new_title" "${f}" "* COMMENT Renamed Comment Cap"
assert_contains "captures apply inline_note" "${f}" "Cap Four: Inline me"
assert_contains "captures apply archived Cap Five" "${cap}_archive" "Cap Five"

# --- 9. clean-dependencies.sh ---
dkr="${work}/dkos"
"${scripts}/create-kos-root.sh" "${dkr}" > /dev/null
"${scripts}/domain.sh" create "${dkr}" Work > /dev/null
df="${dkr}/Work/Work.org"
done_id=$("${scripts}/add-heading.sh" "${df}" "Done Dep" --todo DONE --id)
open_id=$("${scripts}/add-heading.sh" "${df}" "Open Dep" --todo TODO --priority C --id)
"${scripts}/add-heading.sh" "${df}" "Blocked Task" --todo TODO --tag "#alice" --id > /dev/null
"${scripts}/set-heading.sh" property "${df}" "Blocked Task" dependencies "${done_id} ${open_id} missing-id" > /dev/null
# Put worker tag back to verify clean-dependencies strips it too
"${scripts}/set-heading.sh" tag "${df}" "Blocked Task" "#bob"
cd_out=$("${scripts}/clean-dependencies.sh" "${dkr}" Work)
printf '%s\n' "${cd_out}" > "${work}/cd.out"
assert_contains "clean-deps archived DONE" "${work}/cd.out" $'archived\tWork/Work.org\tDone Dep'
assert_contains "clean-deps dropped done dep" "${work}/cd.out" $'dropped\tWork/Work.org\tBlocked Task\t'"${done_id}"$'\tarchived'
assert_contains "clean-deps promoted open dep" "${work}/cd.out" $'promoted\tWork/Work.org\tOpen Dep\t'"${open_id}"
assert_contains "clean-deps unresolved missing-id" "${work}/cd.out" $'unresolved\tWork/Work.org\tBlocked Task\tmissing-id'
assert_contains "clean-deps untagged #bob" "${work}/cd.out" $'untagged\tWork/Work.org\tBlocked Task\t#bob'
assert_contains "clean-deps todo listing" "${work}/cd.out" $'todo\tWork/Work.org\tOpen Dep\t'

# --- 10. librarian-lines.sh ---
ldir="${work}/libtest"
mkdir -p "${ldir}/a" "${ldir}/node_modules/pkg"
printf '# comment\n\n  skill-one  \nskill-two\nskill-one\n' > "${ldir}/a/LIBRARIAN.md"
printf 'ignored-skill\n' > "${ldir}/node_modules/pkg/LIBRARIAN.md"
ll_out=$("${scripts}/librarian-lines.sh" "${ldir}")
assert_eq "librarian-lines dedup+filter" "${ll_out}" $'skill-one\nskill-two'

# --- 11. merge-agents.sh ---
mdir="${work}/agtest"
mkdir -p "${mdir}/sub1" "${mdir}/sub2"
printf 'root content\n' > "${mdir}/AGENTS.md"
printf 'same content\n' > "${mdir}/sub1/AGENTS.md"
printf 'same content\n' > "${mdir}/sub2/AGENTS.md"
ma_out=$("${scripts}/merge-agents.sh" "${mdir}")
printf '%s\n' "${ma_out}" > "${work}/ma.out"
assert_contains "merge-agents root header" "${work}/ma.out" "===== AGENTS.md ====="
assert_contains "merge-agents dedup header" "${work}/ma.out" "(+1 identical)"

# --- 12. missing-emacs exits 1 (not 127) ---
mkdir -p "${work}/nobin"
for b in basename dirname; do ln -s "$(command -v "${b}")" "${work}/nobin/${b}"; done
bash_bin=$(command -v bash)
assert_rc "set-heading exits 1 without emacs" 1 env PATH="${work}/nobin" "${bash_bin}" "${scripts}/set-heading.sh" todo "${f}" "Parent Goal" TODO
assert_rc "captures exits 1 without emacs" 1 env PATH="${work}/nobin" "${bash_bin}" "${scripts}/captures.sh" list "${cap}"
assert_rc "query exits 1 without emacs" 1 env PATH="${work}/nobin" "${bash_bin}" "${scripts}/query.sh" "${f}" '(level >= 1)'

printf '\nSUMMARY: %d passed, %d failed\n' "${pass}" "${fail}"
[[ ${fail} -eq 0 ]]
