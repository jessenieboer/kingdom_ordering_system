---
name: kingdom-ordering-system
description: Route a job to its KOS bot, look up a KOS term, read or write files under `/workspace/<kos-root>`, or run Query, Refile, Archive, or Set a date
---

# kingdom-ordering-system

Kingdom content is org, md, and text files under `/workspace/<kos-root>` on the Grok Bot computer, the single source of truth. Read and edit them in place. The kos-root's name is in your memory; unknown -> ask the ruler and remember it. 

## Bots and Jobs

- **KOS Bootstrapper:** Setup: creates the other bots except Journeymen, helps set up initial skills, lays out the ruler's kingdoms, and sets up emacs on Grok Bot computer.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Scribe:** Capture: puts input received into the capture file or inbox.
- **Courier:** Messages: sends messages to, and receives messages from, destinations outside the KOS bots and files, including delegated tasks to their workers, and keeps `courier.md` entries current.
- **Vizier:** Clarify, Organize, Reflect, and Endeavors: the low-level what. Clarifies and organizes the capture file and other inbox files with the ruler, turns strategy into next actions, runs the weekly review with the ruler, creates each endeavor's directory and Journeyman, and closes obsolete ones.
- **Tactician:** Engage: the how. Delegates tasks, gives them contexts, and helps the ruler choose what to do next.
- **Strategist:** Strategy: the high-level what. Sweeps every domain's vision, iterates with the ruler on vision, dreams, goals, and strategies, prioritizes goals with their dependencies, and reviews the higher horizons with the ruler. Priorities live on goals only.
- **Doctor:** Bot Health: reads the bots' transcripts, diagnoses friction, confusion, and inefficiency, and prescribes fixes.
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
  inbox/captures.org
  <kingdom>/
    <kingdom>.org
    courier.md
    strategy.md
    vision.txt
    <region>/
      <region>.org
      strategy.md
      vision.txt
      <region>/...             regions nest
```

## Implementation of concepts

- **active domain:** a domain named on the `Active:` line of its kingdom's `strategy.md`
- **archive file:** `<file>_archive` beside the source, per `#+ARCHIVE: %s_archive::` at the top of the capture file and each benefit file. Appears on the first archive.
- **benefit:** a heading in the benefit file with a nonempty `intent` property
- **benefit file:** the domain's `<domain name>.org`
- **capture file:** `<kos-root>/inbox/captures.org`
- **domain:** a kingdom or region folder under the kos-root
- **dream:** a benefit whose `intent` is `maybe`
- **endeavor:** a project whose `endeavor` property is a directory or repo link
- **goal:** a benefit whose `intent` is `yes`. Its priority is an org cookie `[#A]`, `[#B]`, or `[#C]` (`[#A]` is highest). The goals it depends on are its `depends` property.
- **inbox:** `<kos-root>/inbox/`
- **kingdom:** a folder directly under the kos-root, except `inbox/`
- **kos-root:** `/workspace/<kos-root>` on the Grok Bot computer
- **project:** a subtree with more than one task; its heading is the benefit it aims at
- **reference:** a heading tagged `reference`
- **region:** a folder under a kingdom or another region
- **ruler:** the user
- **strategy:** the plan in the domain's `strategy.md`
- **task:** a heading with no `intent` property, no `endeavor` property, and no `reference` tag; open tasks are `TODO`, finished ones are `DONE`
- **vision:** the domain's `vision.txt`
- **worker:** an entry in the kingdom's `courier.md` in the shape of `assets/courier.md` (name as heading, preferred method, kinds of tasks), tagged `#<worker>` in the benefit file
