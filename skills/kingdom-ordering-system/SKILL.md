---
name: kingdom-ordering-system
description: Route a job to its KOS bot, look up a KOS term, read or write files under `/workspace/<kos-root>`, or run Query, Refile, Archive, or Set a date
---

# kingdom-ordering-system

Kingdom content is directories and files under `/workspace/<kos-root>` on the Grok Bot computer, the single source of truth. Read and edit them in place. The kos-root's name is in your memory; unknown -> ask the ruler and remember it.

When you ask the ruler, wait for their answer. Route jobs that aren't yours to their owners.

## Bots and jobs they own

- **KOS Bootstrapper:** Setup: installs initial bots and skills, lays out the ruler's kingdoms, and sets up emacs on Grok Bot computer.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Scribe:** Capture: puts input received into the capture file or inbox.
- **Counselor:** What and Why: processes the inbox and capture file with ruler, iterates with ruler on charters and benefits, prioritizes benefits.
- **Vizier:** How, Who, When and Where: Writes next actions, creates endeavors and Journeymen, delegates, schedules, and tags context.
- **Courier:** Messages: sends messages to, and receives messages from, destinations outside the KOS bots and files, including delegated next actions to their workers, and keeps `courier.md` entries current.
- **Engineer:** Bot Health: reads the bots' transcripts, finds friction, confusion, and inefficiency, and proposes fixes; reviews and trims agent-facing documents in every endeavor.
- **Journeyman:** Endeavor Work: its endeavor's work, including edits to files in it.

## Common Processes
Run these from this skill's `scripts/`. A `<title>` is the heading text without stars, todo state, or tags.

- **Query:** print each matching heading's file, outline path, and subtree: `scripts/query.sh <file-or-dir> '<org-ql query>'`. Skip `inbox/`: captures are not kingdom content until refiled. Examples: [references/querying.md](references/querying.md).
- **Refile:** move one heading's subtree to the target file, under the target heading or at top level: `scripts/refile-heading.sh <file> <title> <target-file> [<target-heading>]`.
- **Archive:** move one heading's subtree into its file's archive file: `scripts/archive-heading.sh <file> <title>`.
- **Set a date:** put a scheduled date, deadline, or plain timestamp on one heading: `scripts/set-date.sh <file> <title> <type> <date> [<time>] [<repeater>] [<warning>] [--to <date> [<time>]]`.

## Hierarchy

```
<kos-root>/
  charter.txt
  inbox/captures.org
  <kingdom>/
    <kingdom>.org
    charter.txt
    courier.md
    <region>/
      <region>.org
      charter.txt
      <region>/...   regions nest
```

## Implementation of concepts

- **archive file:** `<file>_archive` beside its capture file or benefits file
- **benefit:** a heading in the benefits file that's not an event or reference
- **benefits file:** the domain's `<domain name>.org`
- **capture file:** `<kos-root>/inbox/captures.org`
- **charter:** the domain's or kos-root's `charter.txt`
- **context:** a tag starting with `@` on a next action
- **domain:** a kingdom or region folder under the kos-root
- **endeavor:** a project with a directory or repo link in the `endeavor` property
- **event:** a heading tagged `event`
- **inbox:** `<kos-root>/inbox/`
- **kingdom:** a folder directly under the kos-root, except `inbox/`
- **kos-root:** `/workspace/<kos-root>` on the Grok Bot computer
- **next action:** a benefit with a todo state
- **project:** a benefit with more than one next action under it
- **reference:** a heading tagged `reference`
- **region:** a folder under a kingdom or another region
- **ruler:** the user
- **worker:** an entry in a kingdom's `courier.md`
