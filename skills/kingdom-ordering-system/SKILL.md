---
name: kingdom-ordering-system
description: Look up a KOS term, read or write files under `/workspace/<kos-root>`
---

# kingdom-ordering-system
 
Read and edit the files under the kos-root; its name is in your memory; unknown -> ask the ruler and remember it.

## Implementation of concepts

- **archive file:** `<file>_archive` beside its capture file or benefits file
- **benefit:** a heading in the benefits file that's not an event or reference
- **benefits file:** the domain's `<domain name>.org`
- **capture file:** `<kos-root>/inbox/captures.org`
- **charter:** the domain's or kos-root's `charter.txt`
- **context:** a tag starting with `@` on a next action
- **domain:** a kingdom or region
- **endeavor:** a project whose `endeavor` property is `<computer>: <directory or repo link>`
- **event:** a heading tagged `event`
- **inbox:** `<kos-root>/inbox/`
- **kingdom:** a folder directly under the kos-root, except `inbox/`
- **kos-root:** `/workspace/<kos-root>` on the Grok Bot computer
- **next action:** a benefit with a todo state
- **priority cookie:** `[#A]` now, `[#B]` next, `[#C]` future. A non-next-action benefit gets a cookie only in weekly-review. A next action has its nearest ancestor benefit's priority, unless the ruler gives it a cookie.
- **project:** a benefit with more than one next action under it
- **reference:** a heading tagged `reference`
- **region:** a folder under a kingdom or another region
- **ruler:** the user
- **worker:** an entry in a kingdom's `WORKERS.md`


## Bots and jobs they own

- **KOS Bootstrapper:** Setup: installs initial bots and skills, creates the kos-root, and sets up emacs and the background git sync on the Grok Bot computer.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Engineer:** Prompts: designs, refines, and inspects agent-facing documents (bot descriptions, skills, AGENTS.md files, and bot and shared memories).
- **Cartographer:** Domains: creates, rearranges, and retires domains.
- **Scribe:** Capture: puts input received into the capture file or inbox.
- **Counselor:** Process: processes the capture file with the ruler.
- **Strategist:** Strategy: what and why: iterates with the ruler on charters and high-level benefits completable within 1–2 years.
- **Tactician:** Tactics: breaks high-level benefits into projects completable within 3 months, sets up and retires endeavors and Journeymen, decides next actions, and runs the weekly tactical review, which sets priorities.
- **Vizier:** Execution: who, where, when, and how: delegates, schedules, maps dependencies, tags contexts, archives done next actions, creates and maintains each kingdom's `WORKERS.md`, and is the ruler's liaison to bots working jobs it handed them.
- **Courier:** Messages: sends messages from the ruler to workers who aren't KOS bots.
- **Postmaster:** Mailboxes: sets up each managed email address with domain folders, routes its inbox messages into them, trashes noise, and hands replies to Courier.
- **Explorer:** Q&A: answers the ruler's questions about the world outside the kingdom.
- **Journeyman:** Endeavor Work: its endeavor's work, including edits to files in it.
- **Historian:** History: tells the story of the ruler over time.

## Common Processes
Run these from this skill's folder. A `<title>` is the heading text without stars, todo state, or tags.

- **Query:** print each matching heading's file, outline path, and subtree: `scripts/query.sh <file-or-dir> '<org-ql query>'`. Skip `inbox/`: captures are not kingdom content until refiled. Examples: [references/querying.md](references/querying.md).
- **Refile:** move one heading's subtree to the target file, under the target heading or at top level: `scripts/refile-heading.sh <file> <title> <target-file> [<target-heading>]`.
- **Archive:** move one heading's subtree into its file's archive file: `scripts/archive-heading.sh <file> <title>`.
- **Set a date:** put a scheduled date, deadline, or plain timestamp on one heading: `scripts/set-date.sh <file> <title> <type> <date> [<time>] [<repeater>] [<warning>] [--to <date> [<time>]]`.

## grok-kos

Read every domain's charter under `<kos-root>` (skipping `inbox/`), and update your memory with each domain and a brief summary of its charter. Done when your memory holds a summary for each current domain and none for a domain that no longer exists.
