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

# --- 13. outline.sh ---
o="${work}/outline.org"
cat > "${o}" <<'EOF'
* [#A] Alpha :work:
** Beta
*** Gamma deep
* Delta :reference:
EOF
ol=$("${scripts}/outline.sh" "${o}")
assert_eq "outline default max level 2" "${ol}" $'* [#A] Alpha :work:\n** Beta\n* Delta :reference:'
ol3=$("${scripts}/outline.sh" --max-level 3 "${o}")
assert_eq "outline --max-level 3" "$(printf '%s\n' "${ol3}" | wc -l)" "4"
olm=$("${scripts}/outline.sh" --match reference "${o}")
assert_eq "outline --match tag" "${olm}" "* Delta :reference:"
assert_rc "outline bad --match regexp exits 1" 1 "${scripts}/outline.sh" --match '[' "${o}"
assert_rc "outline --max-level 0 exits 2" 2 "${scripts}/outline.sh" --max-level 0 "${o}"
assert_rc "outline missing file exits 1" 1 "${scripts}/outline.sh" "${work}/nope.org"

# --- 14. file-capture.sh ---
fc="${work}/fc"
mkdir -p "${fc}/inbox" "${fc}/K"
printf '* Buy milk\n* Read book\n* Ref item\n* Doomed\n' > "${fc}/inbox/captures.org"
printf '* Buy milk\n  existing\n* Top\n' > "${fc}/K/K.org"
fc_out=$("${scripts}/file-capture.sh" "Buy milk" "${fc}/K/K.org" --tag @errand)
printf '%s\n' "${fc_out}" > "${work}/fc.out"
assert_contains "file-capture files when target already has the title" "${work}/fc.out" $'filed\tBuy milk\t'
assert_contains "file-capture reports added tag" "${work}/fc.out" "@errand"
assert_contains "file-capture remaining" "${work}/fc.out" "remaining=3"
assert_contains "file-capture notify yes" "${work}/fc.out" "notify_tactician=yes"
assert_not_contains "file-capture leaves no temporary ID" "${fc}/K/K.org" ":ID:"
fc_ref=$("${scripts}/file-capture.sh" "Ref item" "${fc}/K/K.org" --target-heading Top --tag reference)
printf '%s\n' "${fc_ref}" > "${work}/fc-ref.out"
assert_contains "file-capture reference-only notify no" "${work}/fc-ref.out" "notify_tactician=no"
assert_contains "file-capture under target heading" "${fc}/K/K.org" "** Ref item"
before_cap=$(cat "${fc}/inbox/captures.org")
assert_rc "file-capture missing target heading exits 1" 1 "${scripts}/file-capture.sh" "Read book" "${fc}/K/K.org" --target-heading Nope --tag @x
assert_eq "file-capture failed refile leaves capture untagged" "$(cat "${fc}/inbox/captures.org")" "${before_cap}"
assert_rc "file-capture invalid tag exits 1" 1 "${scripts}/file-capture.sh" "Read book" "${fc}/K/K.org" --tag "bad tag"
assert_eq "file-capture invalid tag leaves capture unchanged" "$(cat "${fc}/inbox/captures.org")" "${before_cap}"
assert_rc "file-capture empty title exits 2" 2 "${scripts}/file-capture.sh" "" "${fc}/K/K.org"

# --- 15. domain-snapshot.sh ---
ds="${work}/ds"
mkdir -p "${ds}/K" "${ds}/inbox"
printf '* DONE Done one\n* [#A] Empty A\n* [#B] Blocked B\n  :PROPERTIES:\n  :dependencies: zzz\n  :END:\n* TODO Open\n' > "${ds}/K/K.org"
printf '# no headings\n' > "${ds}/K/notes.org"
printf '* TODO Inbox item\n' > "${ds}/inbox/captures.org"
printf '* Archived\n' > "${ds}/K/K.org_archive"
ds_out=$("${scripts}/domain-snapshot.sh" "${ds}")
printf '%s\n' "${ds_out}" > "${work}/ds.out"
assert_contains "domain-snapshot dir prints file record" "${work}/ds.out" $'file\t'"${ds}/K/K.org"
assert_contains "domain-snapshot archives DONE" "${work}/ds.out" $'archived\tDone one'
assert_contains "domain-snapshot lists blocked under depends" "${work}/ds.out" $'depends\tBlocked B\t'
assert_contains "domain-snapshot lists empty benefit" "${work}/ds.out" $'empty\t[#A]\tEmpty A'
assert_not_contains "domain-snapshot skips heading-less file" "${work}/ds.out" "notes.org"
assert_not_contains "domain-snapshot skips inbox" "${work}/ds.out" "captures.org"
assert_not_contains "domain-snapshot skips archive" "${work}/ds.out" "K.org_archive"
assert_contains "domain-snapshot moved DONE to archive" "${ds}/K/K.org_archive" "Done one"
if [[ $(id -u) -ne 0 ]]; then
  printf '* Hidden\n' > "${ds}/K/locked.org"
  chmod 000 "${ds}/K/locked.org"
  assert_rc "domain-snapshot unreadable file in dir exits 1" 1 "${scripts}/domain-snapshot.sh" "${ds}"
  assert_rc "prioritize-summary unreadable file in dir exits 1" 1 "${scripts}/prioritize-summary.sh" "${ds}"
  chmod 644 "${ds}/K/locked.org"
  rm -f "${ds}/K/locked.org"
fi

# --- 16. audit-todos.sh ---
at_out=$("${scripts}/audit-todos.sh" "${ds}/K/K.org")
printf '%s\n' "${at_out}" > "${work}/at.out"
assert_contains "audit-todos lists TODO with missing fields" "${work}/at.out" $'todo\tOpen\tOpen\tworkers=--\tcontexts=--\tdates=--\tdeps=--\tmissing: worker, context, date'
assert_rc "audit-todos missing file exits 1" 1 "${scripts}/audit-todos.sh" "${ds}/K/nope.org"

# --- 17. review-benefits.sh ---
rb="${work}/rb"
mkdir -p "${rb}"
printf 'Charter text' > "${rb}/charter.txt"
cat > "${rb}/rb.org" <<'EOF'
* [#A] Goal
** TODO Next
* [#C] Later
** Under C
* Ref :reference:
* Plain
EOF
rb_out=$("${scripts}/review-benefits.sh" "${rb}/rb.org")
assert_eq "review-benefits output" "${rb_out}" $'== charter: '"${rb}"$'/charter.txt\nCharter text\nbenefit\t1\t[#A]\tGoal\tGoal\nbenefit\t1\t--\tPlain\tPlain'

# --- 18. promote-todo.sh ---
pt="${work}/pt.org"
cat > "${pt}" <<'EOF'
* [#A] Blocked
  :PROPERTIES:
  :dependencies: zzz
  :END:
* [#B] Free
* Other
EOF
pt_rc=0
pt_out=$("${scripts}/promote-todo.sh" "${pt}" Blocked Free) || pt_rc=$?
assert_eq "promote-todo blocked exits 1" "${pt_rc}" "1"
printf '%s\n' "${pt_out}" > "${work}/pt.out"
assert_contains "promote-todo reports blocked" "${work}/pt.out" "blocked: Blocked"
assert_contains "promote-todo promotes unblocked" "${work}/pt.out" $'promoted\tFree'
assert_contains "promote-todo marks TODO and clears cookie" "${pt}" "* TODO Free"
assert_contains "promote-todo leaves blocked unchanged" "${pt}" "* [#A] Blocked"
"${scripts}/promote-todo.sh" "${pt}" --force Blocked > /dev/null
assert_contains "promote-todo --force after FILE" "${pt}" "* TODO Blocked"
printf 'Other\r\n\r\n' | "${scripts}/promote-todo.sh" "${pt}" --titles-stdin > /dev/null
assert_contains "promote-todo stdin strips CR" "${pt}" "* TODO Other"
assert_rc "promote-todo empty title exits 2" 2 "${scripts}/promote-todo.sh" "${pt}" ""

# --- 19. prioritize-summary.sh ---
ps="${work}/ps"
mkdir -p "${ps}/K"
cat > "${ps}/K/K.org" <<'EOF'
* [#A] Now
* [#C] Later
** [#C] Later child
* Someday
** Someday child
EOF
ps_out=$("${scripts}/prioritize-summary.sh" "${ps}")
printf '%s\n' "${ps_out}" > "${work}/ps.out"
assert_contains "prioritize-summary ab section" "${work}/ps.out" $'ab\tK\t[#A]\tNow\tNow'
assert_contains "prioritize-summary c section" "${work}/ps.out" $'c\tK\tLater\tLater'
assert_not_contains "prioritize-summary level-1 only by default" "${work}/ps.out" "Later child"
ps_all=$("${scripts}/prioritize-summary.sh" "${ps}" --all)
printf '%s\n' "${ps_all}" > "${work}/ps-all.out"
assert_contains "prioritize-summary --all includes children" "${work}/ps-all.out" "Later child"
assert_contains "prioritize-summary unprioritized child with --all" "${work}/ps-all.out" "Someday child"
mkdir -p "${ps}/empty"
ps_empty=$("${scripts}/prioritize-summary.sh" "${ps}/empty")
assert_eq "prioritize-summary empty dir" "${ps_empty}" $'== deadline\n(none)\n== ab\n(none)\n== c\n(none)\n== unprioritized\n(none)'

# --- 20. batch titles ---
bt="${work}/bt.org"
printf '* B1\n* B2\n* B3\n* B4\n' > "${bt}"
"${scripts}/set-heading.sh" todo "${bt}" B1 B2 TODO
assert_contains "set-heading todo multiple titles B1" "${bt}" "* TODO B1"
assert_contains "set-heading todo multiple titles B2" "${bt}" "* TODO B2"
printf 'B3\r\n' | "${scripts}/set-heading.sh" priority "${bt}" --titles-stdin A
assert_contains "set-heading priority stdin strips CR" "${bt}" "* [#A] B3"
assert_rc "set-heading todo empty title exits 2" 2 "${scripts}/set-heading.sh" todo "${bt}" "" TODO
assert_rc "set-heading priority empty title exits 2" 2 "${scripts}/set-heading.sh" priority "${bt}" "" A
before_bt=$(cat "${bt}")
assert_rc "set-heading batch missing title exits 1" 1 "${scripts}/set-heading.sh" todo "${bt}" B4 Missing DONE
assert_eq "set-heading batch failure changes nothing" "$(cat "${bt}")" "${before_bt}"
rc=0
printf '\n\n' | "${scripts}/archive-heading.sh" "${bt}" --titles-stdin > /dev/null 2>&1 || rc=$?
assert_eq "archive-heading blank stdin exits 2" "${rc}" "2"
printf '* R1\n* R2\n* R3\n' > "${work}/rsrc.org"
printf '* T\n' > "${work}/rdst.org"
"${scripts}/refile-heading.sh" "${work}/rsrc.org" R1 R2 -- "${work}/rdst.org" T
assert_contains "refile-heading multiple titles with --" "${work}/rdst.org" "** R2"
assert_eq "refile-heading multiple titles emptied source" "$(cat "${work}/rsrc.org")" "* R3"
assert_rc "refile-heading empty title exits 2" 2 "${scripts}/refile-heading.sh" "${work}/rsrc.org" "" "${work}/rdst.org"
printf 'R3\r\n' | "${scripts}/refile-heading.sh" "${work}/rsrc.org" --titles-stdin "${work}/rdst.org"
assert_contains "refile-heading stdin strips CR" "${work}/rdst.org" "* R3"
printf '* A1\n* A2\n' > "${work}/asrc.org"
"${scripts}/archive-heading.sh" "${work}/asrc.org" A1 A2
assert_contains "archive-heading multiple titles" "${work}/asrc.org_archive" "A2"

# --- 21. query.sh skips inbox/ ---
qs="${work}/qs"
mkdir -p "${qs}/inbox" "${qs}/K"
printf '* TODO Inbox capture\n' > "${qs}/inbox/captures.org"
printf '* TODO Domain task\n' > "${qs}/K/K.org"
if "${scripts}/query.sh" "${qs}" '(todo "TODO")' --headings-only > "${work}/qs.out" 2> "${work}/qs.err"; then
  assert_contains "query finds domain task" "${work}/qs.out" "Domain task"
  assert_not_contains "query skips inbox" "${work}/qs.out" "Inbox capture"
  "${scripts}/query.sh" "${qs}/inbox" '(todo "TODO")' --headings-only > "${work}/qs-in.out"
  assert_contains "query of inbox itself still searches it" "${work}/qs-in.out" "Inbox capture"
else
  printf 'SKIP: query.sh (%s)\n' "$(head -1 "${work}/qs.err")"
fi

# --- 22. install-kos-sync.sh reports a failed start ---
ih="${work}/insthome"
mkdir -p "${ih}/.local/bin" "${work}/fakebin"
cat > "${ih}/.local/bin/kos-sync" <<'EOF'
#!/usr/bin/env bash
case $1 in status) echo "not running" ;; *) exit 0 ;; esac
EOF
chmod +x "${ih}/.local/bin/kos-sync"
printf '#!/usr/bin/env bash\nexit 0\n' > "${work}/fakebin/install"
chmod +x "${work}/fakebin/install"
assert_rc "install-kos-sync exits 1 when sync is not running" 1 env HOME="${ih}" PATH="${work}/fakebin:${PATH}" "${scripts}/install-kos-sync.sh" "${work}"



# --- 23. kos-sync.sh conflict policy and commit message ---
sy="${work}/sync"
mkdir -p "${sy}/bin"
printf '#!/usr/bin/env bash\nexit 0\n' > "${sy}/bin/notify-send"
chmod +x "${sy}/bin/notify-send"
export GIT_AUTHOR_NAME=kos-test GIT_AUTHOR_EMAIL=kos-test@localhost GIT_COMMITTER_NAME=kos-test GIT_COMMITTER_EMAIL=kos-test@localhost

# sync_setup NAME: bare origin plus a local and an other clone on main, with base files.
sync_setup() {
  local d="${sy}/$1"
  mkdir -p "${d}"
  git -c init.defaultBranch=main init -q --bare "${d}/origin.git"
  git clone -q "${d}/origin.git" "${d}/seed" 2> /dev/null
  (
    cd "${d}/seed"
    printf 'base\n' > conflict.txt
    printf 'base\n' > moddel.txt
    printf 'base\n' > delmod.txt
    printf 'base\n' > keep.txt
    git add -A && git commit -q -m init && git push -q origin HEAD:main
  )
  git clone -q -b main "${d}/origin.git" "${d}/local" 2> /dev/null
  git clone -q -b main "${d}/origin.git" "${d}/other" 2> /dev/null
}

# sync_remote NAME CMD...: commit CMD's changes in the other clone and push them to origin.
sync_remote() {
  local d="${sy}/$1"
  shift
  ( cd "${d}/other" && "$@" && git add -A && git commit -q -m remote && git push -q origin main )
}

# sync_run NAME [VAR=VALUE ...]: run one kos-sync cycle on the local clone.
sync_run() {
  local d="${sy}/$1"
  shift
  env PATH="${sy}/bin:${PATH}" KOS_SYNC_STATE="${d}/state" "$@" "${scripts}/kos-sync.sh" once "${d}/local" > "${d}/out" 2> "${d}/err"
}

sync_content() { cat "$1" 2> /dev/null || printf 'MISSING'; }

sync_pushed() {
  local d="${sy}/$1/local"
  git -C "${d}" fetch -q origin
  [[ $(git -C "${d}" rev-parse HEAD) == "$(git -C "${d}" rev-parse origin/main)" ]] && [[ -z $(git -C "${d}" status --porcelain) ]]
}

sync_no_rebase() {
  local gd
  gd=$(git -C "${sy}/$1/local" rev-parse --absolute-git-dir)
  [[ ! -e "${gd}/rebase-merge" && ! -e "${gd}/rebase-apply" ]]
}

# Content conflict on conflict.txt; local also adds local-only.txt, remote adds remote-only.txt.
sync_content_conflict() {
  sync_setup "$1"
  ( cd "${sy}/$1/local" && printf 'local\n' > conflict.txt && printf 'lo\n' > local-only.txt )
  sync_remote "$1" bash -c 'printf "remote\n" > conflict.txt; printf "ro\n" > remote-only.txt'
}

sync_content_conflict cl
sync_run cl
assert_eq "kos-sync default policy keeps local side of content conflict" "$(sync_content "${sy}/cl/local/conflict.txt")" "local"
assert_eq "kos-sync default policy keeps non-conflicting local change" "$(sync_content "${sy}/cl/local/local-only.txt")" "lo"
assert_eq "kos-sync default policy takes non-conflicting remote change" "$(sync_content "${sy}/cl/local/remote-only.txt")" "ro"
sync_pushed cl && ok "kos-sync default policy pushes resolved result" || bad "kos-sync default policy pushes resolved result"

sync_content_conflict cr
sync_run cr KOS_SYNC_CONFLICT_POLICY=remote
assert_eq "kos-sync remote policy keeps remote side of content conflict" "$(sync_content "${sy}/cr/local/conflict.txt")" "remote"
assert_eq "kos-sync remote policy keeps non-conflicting local change" "$(sync_content "${sy}/cr/local/local-only.txt")" "lo"
assert_eq "kos-sync remote policy takes non-conflicting remote change" "$(sync_content "${sy}/cr/local/remote-only.txt")" "ro"
sync_pushed cr && ok "kos-sync remote policy pushes resolved result" || bad "kos-sync remote policy pushes resolved result"

sync_content_conflict ca
sync_run ca KOS_SYNC_CONFLICT_POLICY=abort
assert_contains "kos-sync abort policy logs CONFLICT" "${sy}/ca/state/sync.log" "CONFLICT: rebase onto origin/main aborted"
assert_eq "kos-sync abort policy keeps local commit" "$(sync_content "${sy}/ca/local/conflict.txt")" "local"
assert_eq "kos-sync abort policy keeps local commit message" "$(git -C "${sy}/ca/local" log -1 --format=%s)" "kos: sync"
sync_no_rebase ca && ok "kos-sync abort policy leaves no rebase in progress" || bad "kos-sync abort policy leaves no rebase in progress"
sync_pushed ca && bad "kos-sync abort policy does not push" || ok "kos-sync abort policy does not push"

assert_rc "kos-sync rejects bad conflict policy" 2 env KOS_SYNC_STATE="${sy}/bp-state" KOS_SYNC_CONFLICT_POLICY=bogus "${scripts}/kos-sync.sh" once "${sy}"

# modify/delete: local modifies moddel.txt, remote deletes it.
sync_setup ml
( cd "${sy}/ml/local" && printf 'localmod\n' > moddel.txt )
sync_remote ml git rm -q moddel.txt
sync_run ml KOS_SYNC_CONFLICT_POLICY=local
assert_eq "kos-sync local policy keeps local modification over remote deletion" "$(sync_content "${sy}/ml/local/moddel.txt")" "localmod"
assert_contains "kos-sync local policy logs modify/delete resolution" "${sy}/ml/state/sync.log" "resolved conflict (local wins): moddel.txt"
sync_pushed ml && ok "kos-sync local policy pushes modify/delete resolution" || bad "kos-sync local policy pushes modify/delete resolution"

sync_setup mr
( cd "${sy}/mr/local" && printf 'localmod\n' > moddel.txt )
sync_remote mr git rm -q moddel.txt
sync_run mr KOS_SYNC_CONFLICT_POLICY=remote
assert_eq "kos-sync remote policy keeps remote deletion over local modification" "$(sync_content "${sy}/mr/local/moddel.txt")" "MISSING"
sync_pushed mr && ok "kos-sync remote policy pushes modify/delete resolution" || bad "kos-sync remote policy pushes modify/delete resolution"

# delete/modify: local deletes delmod.txt, remote modifies it.
sync_setup dl
( cd "${sy}/dl/local" && git rm -q delmod.txt )
sync_remote dl bash -c 'printf "remotemod\n" > delmod.txt'
sync_run dl KOS_SYNC_CONFLICT_POLICY=local
assert_eq "kos-sync local policy keeps local deletion over remote modification" "$(sync_content "${sy}/dl/local/delmod.txt")" "MISSING"
sync_pushed dl && ok "kos-sync local policy pushes delete/modify resolution" || bad "kos-sync local policy pushes delete/modify resolution"

sync_setup dr
( cd "${sy}/dr/local" && git rm -q delmod.txt )
sync_remote dr bash -c 'printf "remotemod\n" > delmod.txt'
sync_run dr KOS_SYNC_CONFLICT_POLICY=remote
assert_eq "kos-sync remote policy keeps remote modification over local deletion" "$(sync_content "${sy}/dr/local/delmod.txt")" "remotemod"
sync_pushed dr && ok "kos-sync remote policy pushes delete/modify resolution" || bad "kos-sync remote policy pushes delete/modify resolution"

# add/add: both sides add add.txt with different content.
sync_setup al
( cd "${sy}/al/local" && printf 'localadd\n' > add.txt )
sync_remote al bash -c 'printf "remoteadd\n" > add.txt'
sync_run al KOS_SYNC_CONFLICT_POLICY=local
assert_eq "kos-sync local policy keeps local side of add/add conflict" "$(sync_content "${sy}/al/local/add.txt")" "localadd"
sync_pushed al && ok "kos-sync local policy pushes add/add resolution" || bad "kos-sync local policy pushes add/add resolution"

sync_setup aar
( cd "${sy}/aar/local" && printf 'localadd\n' > add.txt )
sync_remote aar bash -c 'printf "remoteadd\n" > add.txt'
sync_run aar KOS_SYNC_CONFLICT_POLICY=remote
assert_eq "kos-sync remote policy keeps remote side of add/add conflict" "$(sync_content "${sy}/aar/local/add.txt")" "remoteadd"
sync_pushed aar && ok "kos-sync remote policy pushes add/add resolution" || bad "kos-sync remote policy pushes add/add resolution"

# Commit message.
sync_setup cm
( cd "${sy}/cm/local" && printf 'changed\n' > keep.txt )
sync_run cm KOS_SYNC_COMMIT_MSG="custom sync msg"
assert_eq "kos-sync KOS_SYNC_COMMIT_MSG sets commit message" "$(git -C "${sy}/cm/local" log -1 --format=%s)" "custom sync msg"
sync_pushed cm && ok "kos-sync custom commit message is pushed" || bad "kos-sync custom commit message is pushed"

sync_setup cdflt
( cd "${sy}/cdflt/local" && printf 'changed\n' > keep.txt )
sync_run cdflt
assert_eq "kos-sync default commit message" "$(git -C "${sy}/cdflt/local" log -1 --format=%s)" "kos: sync"


# --- 24. audit-todos.sh multi-file and directory mode ---
atdir="${work}/auditmulti"
mkdir -p "${atdir}/K/sub" "${atdir}/K/inbox" "${atdir}/K/.hidden"
printf '* TODO Open one\n' > "${atdir}/K/K.org"
printf '* TODO Sub task\n' > "${atdir}/K/sub/Sub.org"
printf '* TODO Inbox item\n' > "${atdir}/K/inbox/captures.org"
printf '* TODO Hist\n' > "${atdir}/K/history.org"
printf '* TODO Archived\n' > "${atdir}/K/K.org_archive"
printf '* TODO Hidden\n' > "${atdir}/K/.hidden/H.org"
printf '* TODO Dotfile\n' > "${atdir}/K/.dot.org"
"${scripts}/audit-todos.sh" "${atdir}/K/K.org" > "${work}/at-single.out"
assert_contains "audit-todos single file keeps plain todo record" "${work}/at-single.out" $'todo\tOpen one\tOpen one\tworkers=--\tcontexts=--\tdates=--\tdeps=--\tmissing: worker, context, date'
assert_not_contains "audit-todos single file omits file header" "${work}/at-single.out" $'file\t'
"${scripts}/audit-todos.sh" "${atdir}/K" > "${work}/at-dir.out"
assert_contains "audit-todos directory prints file header for K.org" "${work}/at-dir.out" $'file\t'"${atdir}/K/K.org"
assert_contains "audit-todos directory recurses into subdirectory" "${work}/at-dir.out" $'file\t'"${atdir}/K/sub/Sub.org"
assert_contains "audit-todos directory lists nested TODO" "${work}/at-dir.out" $'todo\tSub task\tSub task\t'
assert_not_contains "audit-todos directory skips inbox" "${work}/at-dir.out" "captures.org"
assert_not_contains "audit-todos directory skips history.org" "${work}/at-dir.out" "history.org"
assert_not_contains "audit-todos directory skips archive files" "${work}/at-dir.out" "K.org_archive"
assert_not_contains "audit-todos directory skips hidden directories" "${work}/at-dir.out" ".hidden"
assert_not_contains "audit-todos directory skips hidden files" "${work}/at-dir.out" ".dot.org"
"${scripts}/audit-todos.sh" "${atdir}/K/K.org" "${atdir}/K/sub/Sub.org" > "${work}/at-two.out"
assert_contains "audit-todos two files print first file header" "${work}/at-two.out" $'file\t'"${atdir}/K/K.org"
assert_contains "audit-todos two files print second file header" "${work}/at-two.out" $'file\t'"${atdir}/K/sub/Sub.org"
"${scripts}/audit-todos.sh" "${atdir}/K/K.org" "${atdir}/K/K.org" > "${work}/at-dup.out"
assert_eq "audit-todos duplicate file is audited once" "$(grep -c $'^file\t' "${work}/at-dup.out")" "1"
assert_rc "audit-todos no arguments exits 2" 2 "${scripts}/audit-todos.sh"

# --- 25. clean-dependencies.sh --issues-only ---
ikr="${work}/ikos"
"${scripts}/create-kos-root.sh" "${ikr}" > /dev/null
"${scripts}/domain.sh" create "${ikr}" Work > /dev/null
ifl="${ikr}/Work/Work.org"
idone=$("${scripts}/add-heading.sh" "${ifl}" "Done Dep" --todo DONE --id)
iopen=$("${scripts}/add-heading.sh" "${ifl}" "Open Dep" --todo TODO --priority C --id)
"${scripts}/add-heading.sh" "${ifl}" "Blocked Task" --todo TODO --id > /dev/null
"${scripts}/set-heading.sh" property "${ifl}" "Blocked Task" dependencies "${idone} ${iopen} missing-id" > /dev/null
"${scripts}/clean-dependencies.sh" "${ikr}" Work > "${work}/cd-default.out"
assert_contains "clean-deps default lists todo with no dependencies" "${work}/cd-default.out" $'todo\tWork/Work.org\tOpen Dep\t'
# Fresh fixture so --issues-only sees the same starting state.
ikr2="${work}/ikos2"
"${scripts}/create-kos-root.sh" "${ikr2}" > /dev/null
"${scripts}/domain.sh" create "${ikr2}" Work > /dev/null
ifl2="${ikr2}/Work/Work.org"
idone2=$("${scripts}/add-heading.sh" "${ifl2}" "Done Dep" --todo DONE --id)
iopen2=$("${scripts}/add-heading.sh" "${ifl2}" "Open Dep" --todo TODO --priority C --id)
"${scripts}/add-heading.sh" "${ifl2}" "Blocked Task" --todo TODO --id > /dev/null
"${scripts}/set-heading.sh" property "${ifl2}" "Blocked Task" dependencies "${idone2} ${iopen2} missing-id" > /dev/null
"${scripts}/clean-dependencies.sh" --issues-only "${ikr2}" Work > "${work}/cd-issues.out"
assert_contains "clean-deps --issues-only keeps unresolved issue" "${work}/cd-issues.out" $'unresolved\tWork/Work.org\tBlocked Task\tmissing-id'
assert_contains "clean-deps --issues-only keeps todo that has dependencies" "${work}/cd-issues.out" $'todo\tWork/Work.org\tBlocked Task\t'
assert_not_contains "clean-deps --issues-only omits todo with no dependencies" "${work}/cd-issues.out" $'todo\tWork/Work.org\tOpen Dep\t'
assert_contains "clean-deps --issues-only still archives DONE" "${work}/cd-issues.out" $'archived\tWork/Work.org\tDone Dep'
assert_rc "clean-deps --issues-only after kos-root exits 2" 2 "${scripts}/clean-dependencies.sh" "${ikr2}" Work --issues-only

# --- 26. stage-skill.sh ---
export KOS_SKILL_STAGING_ROOT="${work}/skill-staging"
ssrc="${work}/stage-src"
mkdir -p "${ssrc}/refs" "${ssrc}/scripts"
cat > "${ssrc}/SKILL.md" << 'EOF'
---
name: "demo-skill"
description: "A demo skill."
---
# demo-skill

Body line.
EOF
printf 'aux\n' > "${ssrc}/refs/note.md"
printf '#!/bin/sh\necho hi\n' > "${ssrc}/scripts/run.sh"
chmod 755 "${ssrc}/scripts/run.sh"
ss_id="kos-scripts-stage-skill-test"
"${scripts}/stage-skill.sh" stage "${ssrc}" "${ss_id}" > "${work}/ss-stage.out"
assert_contains "stage-skill stage prints staging dir" "${work}/ss-stage.out" "STAGING_DIR=${KOS_SKILL_STAGING_ROOT}/${ss_id}"
assert_contains "stage-skill stage prints body file" "${work}/ss-stage.out" "BODY_FILE=${KOS_SKILL_STAGING_ROOT}/${ss_id}.body.md"
assert_contains "stage-skill stage counts auxiliary files" "${work}/ss-stage.out" "AUX_COUNT=2"
assert_contains "stage-skill stage prints name" "${work}/ss-stage.out" "NAME=demo-skill"
assert_contains "stage-skill stage prints description" "${work}/ss-stage.out" "DESCRIPTION=A demo skill."
assert_eq "stage-skill body drops frontmatter" "$(cat "${KOS_SKILL_STAGING_ROOT}/${ss_id}.body.md")" $'# demo-skill\n\nBody line.'
assert_eq "stage-skill stages auxiliary file" "$(cat "${KOS_SKILL_STAGING_ROOT}/${ss_id}/refs/note.md")" "aux"
assert_eq "stage-skill keeps auxiliary executable bit" "$(stat -c '%a' "${KOS_SKILL_STAGING_ROOT}/${ss_id}/scripts/run.sh")" "755"
assert_rc "stage-skill rejects invalid skill id" 2 "${scripts}/stage-skill.sh" stage "${ssrc}" '../evil'
mkdir -p "${work}/stage-empty"
assert_rc "stage-skill missing SKILL.md exits 2" 2 "${scripts}/stage-skill.sh" stage "${work}/stage-empty" "${ss_id}-empty"
mkdir -p "${work}/stage-nofm"
printf '# no frontmatter\n' > "${work}/stage-nofm/SKILL.md"
assert_rc "stage-skill missing frontmatter exits 2" 2 "${scripts}/stage-skill.sh" stage "${work}/stage-nofm" "${ss_id}-nofm"
assert_rc "stage-skill missing command exits 2" 2 "${scripts}/stage-skill.sh"
swf="${work}/stage-workflows"
mkdir -p "${swf}/${ss_id}"
printf 'installed skill md\n' > "${swf}/${ss_id}/SKILL.md"
"${scripts}/stage-skill.sh" restore "${ss_id}" "${swf}" > "${work}/ss-restore.out"
assert_contains "stage-skill restore reports restored count" "${work}/ss-restore.out" $'restored\t2\t'"${swf}/${ss_id}"
assert_eq "stage-skill restore leaves installed SKILL.md unchanged" "$(cat "${swf}/${ss_id}/SKILL.md")" "installed skill md"
assert_eq "stage-skill restore copies auxiliary file" "$(cat "${swf}/${ss_id}/refs/note.md")" "aux"
assert_eq "stage-skill restore preserves executable bit" "$(stat -c '%a' "${swf}/${ss_id}/scripts/run.sh")" "755"
if [[ ! -e "${KOS_SKILL_STAGING_ROOT}/${ss_id}" && ! -e "${KOS_SKILL_STAGING_ROOT}/${ss_id}.body.md" ]]; then
  ok "stage-skill restore removes staging directory and body file"
else
  bad "stage-skill restore removes staging directory and body file"
fi
assert_rc "stage-skill restore missing staging exits 1" 1 "${scripts}/stage-skill.sh" restore "${ss_id}" "${swf}"
if grep -Fq python3 "${scripts}/stage-skill.sh"; then
  bad "stage-skill.sh does not use python3"
else
  ok "stage-skill.sh does not use python3"
fi
unset KOS_SKILL_STAGING_ROOT
printf '\nSUMMARY: %d passed, %d failed\n' "${pass}" "${fail}"
[[ ${fail} -eq 0 ]]
