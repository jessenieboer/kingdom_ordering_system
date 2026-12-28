#!/usr/bin/env bash
# Keep a kos-root git repo in sync with its origin: commit local changes, rebase onto the remote, push.
# Usage: kos-sync once [KOS-ROOT] | ensure [KOS-ROOT] | stop | status
#   once    run one sync cycle now
#   ensure  start the background loop if it is not running; KOS-ROOT is saved for the loop and for later calls
#   stop    stop the background loop
#   status  print whether the loop runs, its root, and the log's last lines
# Env: KOS_SYNC_STATE (default ~/.local/state/kos-sync), KOS_SYNC_INTERVAL seconds (default 60),
#   KOS_SYNC_COMMIT_MSG (default "kos: sync"),
#   KOS_SYNC_CONFLICT_POLICY: local (default) keeps this repo's version of each conflicting path,
#   remote keeps origin's version, abort stops the rebase and logs CONFLICT. Non-conflicting local changes are kept.
# Requires: bash 4.4+, git, flock, setsid, nohup.
# Exit codes: 0 success (a skipped or failed cycle is logged, not fatal), 2 bad usage, bad policy, or no KOS-ROOT, 127 missing command.
# No -e or pipefail on purpose: one failed git step must not kill the loop; every step is checked explicitly.
set -Eu
for cmd in git flock; do
  command -v "${cmd}" > /dev/null 2>&1 || {
    printf '%s\n' "kos-sync: missing command: ${cmd}" >&2
    exit 127
  }
done
state=${KOS_SYNC_STATE:-${HOME}/.local/state/kos-sync}
interval=${KOS_SYNC_INTERVAL:-60}
commit_msg=${KOS_SYNC_COMMIT_MSG:-kos: sync}
policy=${KOS_SYNC_CONFLICT_POLICY:-local}
case "${policy}" in
  local | remote | abort) ;;
  *)
    printf '%s\n' "kos-sync: KOS_SYNC_CONFLICT_POLICY must be local, remote, or abort (got: ${policy})" >&2
    exit 2
    ;;
esac
mkdir -p -- "${state}"

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "${state}/sync.log"; }

# Log a problem once until the message changes.
note() {
  if [[ $(cat "${state}/last-note" 2> /dev/null) == "$*" ]]; then
    return 0
  fi
  printf '%s' "$*" > "${state}/last-note"
  log "$*"
  if [[ $1 == CONFLICT:* ]] && command -v notify-send > /dev/null 2>&1; then
    notify-send -u critical "kos-sync conflict" "$*" > /dev/null 2>&1 || true
  fi
}

saved_root() { cat "${state}/root" 2> /dev/null; }

rebasing() {
  local d
  d=$(git -C "$1" rev-parse --path-format=absolute --git-dir)
  [[ -e "${d}/rebase-merge" || -e "${d}/rebase-apply" ]]
}

brief() { grep -E "^(CONFLICT|error|fatal|remote:)" | head -3 | tr "\n" " "; }

# Resolve every stopped rebase step in favor of side (HEAD: origin's version; REBASE_HEAD: the replayed local commit).
# Returns 1 if the rebase is still stopped after a failure or 100 steps.
resolve_rebase() {
  local root=$1 side=$2 label=$3 step=0 path
  while rebasing "${root}"; do
    step=$((step + 1))
    if ((step > 100)); then
      return 1
    fi
    while IFS= read -r -d '' path; do
      if git -C "${root}" cat-file -e "${side}:${path}" 2> /dev/null; then
        git -C "${root}" checkout "${side}" -- "${path}" && git -C "${root}" add -- "${path}" || return 1
      else
        git -C "${root}" rm -f -q -- "${path}" || return 1
      fi
      log "resolved conflict (${label}): ${path}"
    done < <(git -C "${root}" diff --name-only --diff-filter=U -z)
    if [[ -n $(git -C "${root}" diff --name-only --diff-filter=U) ]]; then
      return 1
    fi
    if git -C "${root}" diff --cached --quiet; then
      GIT_EDITOR=true git -C "${root}" rebase --skip > /dev/null 2>&1 || true
    else
      GIT_EDITOR=true git -C "${root}" -c user.name="${GIT_AUTHOR_NAME:-KOS Sync}" -c user.email="${GIT_AUTHOR_EMAIL:-kos-sync@localhost}" rebase --continue > /dev/null 2>&1 || true
    fi
  done
}

cycle() {
  local root=$1 out branch before
  local -a pull_opts=(pull --rebase --autostash -q)
  git -C "${root}" rev-parse --is-inside-work-tree > /dev/null 2>&1 || {
    note "skip: ${root} is not a git repo"
    return 0
  }
  git -C "${root}" remote get-url origin > /dev/null 2>&1 || {
    note "skip: ${root} has no origin remote"
    return 0
  }
  branch=$(git -C "${root}" symbolic-ref --short -q HEAD) || {
    note "skip: detached HEAD in ${root}"
    return 0
  }
  if rebasing "${root}"; then
    note "skip: rebase in progress in ${root}"
    return 0
  fi

  if [[ -n $(git -C "${root}" status --porcelain) ]]; then
    git -C "${root}" add -A
    if out=$(git -C "${root}" -c user.name="${GIT_AUTHOR_NAME:-KOS Sync}" -c user.email="${GIT_AUTHOR_EMAIL:-kos-sync@localhost}" commit -q -m "${commit_msg}" 2>&1); then
      log "committed local changes"
    else
      note "commit failed: $(brief <<< "${out}")"
      return 0
    fi
  fi

  case "${policy}" in
    remote) pull_opts+=(-X ours) ;;
    local) pull_opts+=(-X theirs) ;;
  esac
  pull_opts+=(origin "${branch}")

  if git -C "${root}" ls-remote --exit-code --heads origin "${branch}" > /dev/null 2>&1; then
    before=$(git -C "${root}" rev-parse HEAD)
    if ! out=$(git -C "${root}" -c user.name="${GIT_AUTHOR_NAME:-KOS Sync}" -c user.email="${GIT_AUTHOR_EMAIL:-kos-sync@localhost}" "${pull_opts[@]}" 2>&1); then
      if rebasing "${root}" && [[ ${policy} != abort ]]; then
        if [[ ${policy} == remote ]]; then
          resolve_rebase "${root}" HEAD "remote wins" || true
        else
          resolve_rebase "${root}" REBASE_HEAD "local wins" || true
        fi
        if rebasing "${root}"; then
          git -C "${root}" rebase --abort || true
          note "CONFLICT: could not resolve rebase onto origin/${branch} (${policy} wins); rebase aborted, local commits kept in ${root}: $(brief <<< "${out}")"
          return 0
        fi
        log "resolved rebase onto origin/${branch} (${policy} wins)"
      elif rebasing "${root}"; then
        git -C "${root}" rebase --abort
        note "CONFLICT: rebase onto origin/${branch} aborted; local commits kept, resolve by hand in ${root}: $(brief <<< "${out}")"
        return 0
      else
        note "pull failed: $(brief <<< "${out}")"
        return 0
      fi
    fi
    if [[ $(git -C "${root}" rev-parse HEAD) != "${before}" ]]; then
      log "pulled remote changes"
    fi
  fi

  if [[ -z $(git -C "${root}" rev-parse -q --verify "origin/${branch}") ]] \
    || [[ $(git -C "${root}" rev-list --count "origin/${branch}..HEAD") != 0 ]]; then
    if out=$(git -C "${root}" push -q -u origin "${branch}" 2>&1); then
      log "pushed ${branch}"
    else
      note "push failed: $(brief <<< "${out}")"
      return 0
    fi
  fi
  : > "${state}/last-note"
}

once() {
  local root=${1:-$(saved_root)}
  if [[ -z ${root} ]]; then
    printf '%s\n' "kos-sync: no KOS-ROOT given or saved" >&2
    return 2
  fi
  ( 
    flock -n 9 || exit 0
    cycle "${root}"
  ) 9> "${state}/cycle.lock"
}

run() {
  local root
  exec 8> "${state}/daemon.lock"
  flock -n 8 || exit 0
  printf '%s\n' "$$" > "${state}/pid"
  while :; do
    root=$(saved_root)
    if [[ -n ${root} ]]; then
      once "${root}" 8>&-
    fi
    sleep "${interval}" 8>&-
  done
}

running() { ! flock -n "${state}/daemon.lock" true 2> /dev/null; }

case "${1:-}" in
  once) once "${2:-}" ;;
  ensure)
    if [[ -n ${2:-} ]]; then
      printf '%s' "$2" > "${state}/root"
    fi
    if [[ -z $(saved_root) ]]; then
      printf '%s\n' "kos-sync: no KOS-ROOT given or saved" >&2
      exit 2
    fi
    if ! running; then
      setsid nohup "$0" run > /dev/null 2>&1 < /dev/null &
    fi
    ;;
  stop)
    if running && kill -- "$(cat "${state}/pid")"; then
      printf '%s\n' "stopped"
    else
      printf '%s\n' "not running"
    fi
    ;;
  status)
    if running; then
      printf '%s\n' "running pid $(cat "${state}/pid") root $(saved_root)"
    else
      printf '%s\n' "not running"
    fi
    tail -n 5 "${state}/sync.log" 2> /dev/null
    ;;
  run) run ;;
  *)
    sed -n '2,10p' "$0" >&2
    exit 2
    ;;
esac
