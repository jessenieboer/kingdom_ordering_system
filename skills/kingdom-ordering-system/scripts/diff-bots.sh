#!/usr/bin/env bash
# Compare saved bot JSON descriptions with live bot profiles, matched by name.
# Usage: diff-bots.sh [--agents-dir DIR] BOTS-DIR-OR-FILE
# BOTS-DIR-OR-FILE: a directory of bot JSON files (bots/*.json), or one bot JSON file.
# A bot JSON holds the name and description at top level or under "profile".
# Live profiles: DIR/*/profile.json (default DIR: /home/box/agent-data/agents).
# Prints only bots whose description differs, plus bot JSON files with no live
# match or an ambiguous live match, each with a unified diff of the description
# (saved bot JSON first, live profile second).
# Exit codes: 0 all match, 1 any difference or missing match, 2 usage or path error.
set -Eeuo pipefail

usage() {
  printf '%s\n' "Usage: diff-bots.sh [--agents-dir DIR] BOTS-DIR-OR-FILE" >&2
}

agents_dir=/home/box/agent-data/agents
target=
while [[ $# -gt 0 ]]; do
  case $1 in
    --agents-dir)
      if [[ $# -lt 2 ]]; then usage; exit 2; fi
      agents_dir=$2
      shift 2
      ;;
    --agents-dir=*)
      agents_dir=${1#--agents-dir=}
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      break
      ;;
    -*)
      printf 'diff-bots.sh: unknown option: %s\n' "$1" >&2
      usage
      exit 2
      ;;
    *)
      if [[ -n $target ]]; then usage; exit 2; fi
      target=$1
      shift
      ;;
  esac
done
if [[ $# -gt 0 ]]; then
  if [[ -n $target || $# -gt 1 ]]; then usage; exit 2; fi
  target=$1
fi
if [[ -z $target ]]; then usage; exit 2; fi
if [[ ! -e $target ]]; then
  printf 'diff-bots.sh: no such path: %s\n' "$target" >&2
  exit 2
fi
if [[ ! -d $agents_dir ]]; then
  printf 'diff-bots.sh: agents dir not found: %s\n' "$agents_dir" >&2
  exit 2
fi
if ! command -v python3 >/dev/null 2>&1; then
  printf '%s\n' "diff-bots.sh: python3 is required" >&2
  exit 2
fi
if ! command -v diff >/dev/null 2>&1; then
  printf '%s\n' "diff-bots.sh: diff is required" >&2
  exit 2
fi

python3 - "$agents_dir" "$target" <<'PY'
import difflib
import glob
import json
import os
import sys

agents_dir, target = sys.argv[1], sys.argv[2]


def fail(msg):
    print(f"diff-bots.sh: {msg}", file=sys.stderr)
    sys.exit(2)


def load(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError) as exc:
        fail(f"cannot read JSON {path}: {exc}")


def fields(data):
    if not isinstance(data, dict):
        return None, None
    prof = data.get("profile") if isinstance(data.get("profile"), dict) else data
    name = prof.get("name", data.get("name"))
    desc = prof.get("description", data.get("description"))
    if desc is None:
        desc = ""
    if not isinstance(desc, str):
        desc = json.dumps(desc, ensure_ascii=False)
    return name, desc


if os.path.isdir(target):
    bot_files = sorted(glob.glob(os.path.join(target, "*.json")))
    if not bot_files:
        fail(f"no *.json bot files in {target}")
elif os.path.isfile(target):
    bot_files = [target]
else:
    fail(f"not a file or directory: {target}")

live = {}
for path in sorted(glob.glob(os.path.join(agents_dir, "*", "profile.json"))):
    name, desc = fields(load(path))
    if isinstance(name, str) and name:
        live.setdefault(name, []).append((path, desc))

changed = 0
matched = 0
for path in bot_files:
    name, desc = fields(load(path))
    if not isinstance(name, str) or not name:
        print(f"== {os.path.basename(path)}: no bot name in JSON")
        changed += 1
        continue
    hits = live.get(name, [])
    if not hits:
        print(f"== {name}: no live profile ({path})")
        changed += 1
        continue
    if len(hits) > 1:
        print(f"== {name}: {len(hits)} live profiles share this name: " + ", ".join(p for p, _ in hits))
        changed += 1
        continue
    live_path, live_desc = hits[0]
    matched += 1
    if desc == live_desc:
        continue
    changed += 1
    print(f"== {name}: description differs")
    a = desc.splitlines(keepends=True)
    b = live_desc.splitlines(keepends=True)
    for line in difflib.unified_diff(a, b, fromfile=f"bot:{path}", tofile=f"live:{live_path}"):
        sys.stdout.write(line if line.endswith("\n") else line + "\n\\ No newline at end of file\n")

if changed:
    print(f"diff-bots: {changed} of {len(bot_files)} bot files differ, are unmatched, or are ambiguous")
    sys.exit(1)
print(f"diff-bots: all {len(bot_files)} bot files match live profiles")
sys.exit(0)
PY
