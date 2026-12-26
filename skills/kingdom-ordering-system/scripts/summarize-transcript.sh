#!/usr/bin/env bash
# Summarize a saved transcript dump: tool-call counts, errors, retries, largest results.
# Usage: summarize-transcript.sh [--top N] [JSONL-FILE]
# Reads stdin when JSONL-FILE is omitted or is -.
# Accepts JSONL (one message per line) or one JSON document (an array of messages,
# or an object with a "messages" array). A message may hold content blocks directly
# or under "message". Blocks: text, thinking, tool_use, tool_result.
# Prints:
#   messages and tool calls, with counts by tool name
#   errors: tool results flagged as errors, failed statuses, non-zero exit codes
#   retries: a tool call repeating the same tool and input as an earlier call
#   the top N largest tool results (default 10) by character size, with position and tool
# Exit codes: 0 success, 2 usage, unreadable input, or input that is not JSON.
set -Eeuo pipefail

usage() {
  printf '%s\n' "Usage: summarize-transcript.sh [--top N] [JSONL-FILE]" >&2
}

top=10
file=
while [[ $# -gt 0 ]]; do
  case $1 in
    --top)
      if [[ $# -lt 2 ]]; then usage; exit 2; fi
      top=$2
      shift 2
      ;;
    --top=*)
      top=${1#--top=}
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      if [[ $# -gt 0 ]]; then
        if [[ -n $file || $# -gt 1 ]]; then usage; exit 2; fi
        file=$1
        shift
      fi
      ;;
    -)
      file=-
      shift
      ;;
    -*)
      printf 'summarize-transcript.sh: unknown option: %s\n' "$1" >&2
      usage
      exit 2
      ;;
    *)
      if [[ -n $file ]]; then usage; exit 2; fi
      file=$1
      shift
      ;;
  esac
done

if [[ ! $top =~ ^[0-9]+$ ]]; then
  printf 'summarize-transcript.sh: --top must be a non-negative integer: %s\n' "$top" >&2
  exit 2
fi
if [[ -n $file && $file != - && ! -f $file ]]; then
  printf 'summarize-transcript.sh: no such file: %s\n' "$file" >&2
  exit 2
fi
if ! command -v python3 >/dev/null 2>&1; then
  printf '%s\n' "summarize-transcript.sh: python3 is required" >&2
  exit 2
fi

input=$file
if [[ -z $input ]]; then input=-; fi

# The Python program arrives on fd 3 so stdin stays free for a transcript piped in.
python3 /dev/fd/3 "$top" "$input" 3<<'PY'
import json
import re
import sys
from collections import Counter

top = int(sys.argv[1])
path = sys.argv[2]


def die(msg):
    print(f"summarize-transcript.sh: {msg}", file=sys.stderr)
    sys.exit(2)


try:
    if path == "-":
        raw = sys.stdin.read()
    else:
        with open(path, encoding="utf-8") as fh:
            raw = fh.read()
except OSError as exc:
    die(f"cannot read {path}: {exc}")

if not raw.strip():
    die("empty input")


def as_messages(doc):
    if isinstance(doc, list):
        return doc
    if isinstance(doc, dict):
        if isinstance(doc.get("messages"), list):
            return doc["messages"]
        return [doc]
    return None


messages = None
try:
    messages = as_messages(json.loads(raw))
except ValueError:
    messages = None

bad_lines = 0
if messages is None:
    messages = []
    for lineno, line in enumerate(raw.splitlines(), 1):
        if not line.strip():
            continue
        try:
            obj = json.loads(line)
        except ValueError:
            bad_lines += 1
            continue
        part = as_messages(obj)
        if part is None:
            bad_lines += 1
            continue
        messages.extend(part)
    if not messages:
        die("input is not JSON or JSONL")


def blocks_of(msg):
    if not isinstance(msg, dict):
        return []
    content = msg.get("content")
    inner = msg.get("message")
    if content is None and isinstance(inner, dict):
        content = inner.get("content")
    if content is None and isinstance(inner, list):
        content = inner
    if isinstance(content, str):
        return [{"type": "text", "text": content}]
    if isinstance(content, list):
        return content
    return []


def text_of(value):
    if value is None:
        return ""
    if isinstance(value, str):
        return value
    if isinstance(value, list):
        parts = []
        for item in value:
            if isinstance(item, dict) and isinstance(item.get("text"), str):
                parts.append(item["text"])
            else:
                parts.append(text_of(item))
        return "".join(parts)
    if isinstance(value, dict):
        return json.dumps(value, ensure_ascii=False, sort_keys=True)
    return str(value)


EXIT_RE = re.compile(
    r"(?:exit(?:ed)?(?:\s+with)?(?:\s+code)?|exitCode|exit_code|status)\s*[:=]?\s*(-?\d+)",
    re.IGNORECASE,
)


def find_exit_codes(value, found):
    if isinstance(value, dict):
        for key, val in value.items():
            if key in ("exitCode", "exit_code", "exitcode") and isinstance(val, int) and not isinstance(val, bool):
                found.append(val)
            elif key in ("exitCode", "exit_code") and isinstance(val, str) and re.fullmatch(r"-?\d+", val):
                found.append(int(val))
            else:
                find_exit_codes(val, found)
    elif isinstance(value, list):
        for item in value:
            find_exit_codes(item, found)
    elif isinstance(value, str):
        for m in EXIT_RE.finditer(value):
            found.append(int(m.group(1)))


def result_error(block):
    reasons = []
    if block.get("is_error") is True or block.get("isError") is True:
        reasons.append("is_error")
    result = block.get("result", block.get("content"))
    if isinstance(result, dict):
        if result.get("error") not in (None, False, "", []):
            reasons.append("error")
        status = result.get("status")
        if isinstance(status, str) and status.lower() in ("error", "failed", "failure", "killed"):
            reasons.append(f"status {status}")
        if result.get("success") is False:
            reasons.append("success false")
    codes = []
    find_exit_codes(result, codes)
    nonzero = sorted({c for c in codes if c != 0})
    if nonzero:
        reasons.append("exit " + ",".join(str(c) for c in nonzero))
    return reasons


calls = []          # (position, name, input_key)
results = []        # (position, name, size, reasons)
by_tool = Counter()
call_ids = {}
seen_calls = Counter()
retries = []
errors = []

for index, msg in enumerate(messages, 1):
    if not isinstance(msg, dict):
        continue
    position = msg.get("position", index)
    role = msg.get("role", "?")
    for block in blocks_of(msg):
        if not isinstance(block, dict):
            continue
        btype = block.get("type")
        if btype == "tool_use" or (btype is None and "input" in block and "name" in block and role == "assistant"):
            name = block.get("name") or "?"
            by_tool[name] += 1
            key = (name, json.dumps(block.get("input"), ensure_ascii=False, sort_keys=True))
            seen_calls[key] += 1
            if block.get("id"):
                call_ids[block["id"]] = name
            calls.append((position, name))
            if seen_calls[key] > 1:
                retries.append((position, name, seen_calls[key]))
        elif btype == "tool_result" or role == "tool":
            name = block.get("name")
            if not name:
                name = call_ids.get(block.get("tool_use_id"), "?")
            payload = block.get("result", block.get("content"))
            size = len(text_of(payload))
            reasons = result_error(block)
            results.append((position, name, size))
            if reasons:
                errors.append((position, name, "; ".join(reasons)))

print(f"messages: {len(messages)}")
if bad_lines:
    print(f"unparsed lines: {bad_lines}")
print(f"tool calls: {len(calls)}")
print(f"tool results: {len(results)}")
if by_tool:
    print("calls by tool:")
    for name, count in sorted(by_tool.items(), key=lambda kv: (-kv[1], kv[0])):
        print(f"  {count}\t{name}")

print(f"errors: {len(errors)}")
for position, name, reason in errors:
    print(f"  pos {position}\t{name}\t{reason}")

print(f"retries: {len(retries)}")
for position, name, n in retries:
    print(f"  pos {position}\t{name}\trepeat #{n} of same input")

ranked = sorted(results, key=lambda r: (-r[2], str(r[0])))[:top]
print(f"largest tool results (top {top}):")
for position, name, size in ranked:
    print(f"  {size}\tpos {position}\t{name}")
PY
