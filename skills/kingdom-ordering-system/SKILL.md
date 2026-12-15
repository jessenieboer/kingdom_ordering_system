---
name: kingdom-ordering-system
description: Route a job to its KOS bot, look up a KOS term, read or write files under `/workspace/<kos-root>`, or run Query, Refile, Archive, or Set a date
---

# kingdom-ordering-system

Kingdom content is the directories and files under the kos-root, the single source of truth. Read and edit them in place. The kos-root's name is in your memory; unknown -> ask the ruler and remember it.

Ask the ruler in your own chat, even when another bot started the job, and wait for their answer; never ask a bot to relay a question to the ruler or pass the ruler's answers between bots. Exception: Vizier is the ruler's liaison for work it hands out. It routes those jobs to bots, brings their results and questions to the ruler, and passes the ruler's answers back; a bot working a job Vizier handed it sends its results and questions to Vizier. Route jobs that aren't yours to their owners. Bots message each other directly with SendToAgent, with no mediator.

## Bots and jobs they own

- **KOS Bootstrapper:** Setup: installs initial bots and skills, creates the kos-root, and sets up emacs and the background git sync on Grok Bot computer.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Engineer:** Prompts: designs, refines, and inspects agent-facing documents (bot descriptions, skills, AGENTS.md files, and bot and shared memories).
- **Cartographer:** Domains: creates, rearranges, and retires domains.
- **Scribe:** Capture: puts input received into the capture file or inbox.
- **Counselor:** What and Why: processes the capture file with ruler, iterates with ruler on charters and benefits, prioritizes benefits.
- **Vizier:** Who, Where, When, and How: Writes next actions, sets up and retires endeavors and Journeymen, delegates, schedules, and tags context, and creates and maintains each kingdom's `WORKERS.md`.
- **Courier:** Messages: sends messages from ruler.
- **Postmaster:** Mailboxes: sets up each managed email address with the domain hierarchy as folders, routes inbox messages into their domain's folder, trashes noise, offers platform rules for recurring senders, and hands replies to Courier.
- **Explorer:** Q&A: answers the ruler's questions about the world outside the kingdom.
- **Journeyman:** Endeavor Work: its endeavor's work, including edits to files in it.
- **Historian** History: tells the story of the ruler over time.

## Common Processes
Run these from this skill's folder. A `<title>` is the heading text without stars, todo state, or tags.

- **Query:** print each matching heading's file, outline path, and subtree: `scripts/query.sh <file-or-dir> '<org-ql query>'`. Skip `inbox/`: captures are not kingdom content until refiled. Examples: [references/querying.md](references/querying.md).
- **Refile:** move one heading's subtree to the target file, under the target heading or at top level: `scripts/refile-heading.sh <file> <title> <target-file> [<target-heading>]`.
- **Archive:** move one heading's subtree into its file's archive file: `scripts/archive-heading.sh <file> <title>`.
- **Set a date:** put a scheduled date, deadline, or plain timestamp on one heading: `scripts/set-date.sh <file> <title> <type> <date> [<time>] [<repeater>] [<warning>] [--to <date> [<time>]]`.

## Implementation of concepts

- **archive file:** `<file>_archive` beside its capture file or benefits file
- **benefit:** a heading in the benefits file that's not an event or reference
- **benefits file:** the domain's `<domain name>.org`
- **capture file:** `<kos-root>/inbox/captures.org`
- **charter:** the domain's or kos-root's `charter.txt`
- **context:** a tag starting with `@` on a next action
- **domain:** a kingdom or region folder under the kos-root
- **endeavor:** a project whose `endeavor` property holds the computer holding it, a colon, a space, and its directory or repo link: `<computer>: <directory or repo link>`
- **event:** a heading tagged `event`
- **inbox:** `<kos-root>/inbox/`
- **kingdom:** a folder directly under the kos-root, except `inbox/`
- **kos-root:** `/workspace/<kos-root>` on the Grok Bot computer
- **next action:** a benefit with a todo state
- **priority cookie:** `[#A]` now, `[#B]` next, `[#C]` future. A non-next-action benefit gets a cookie only in `strategize`. A next action has its nearest ancestor benefit's priority, unless the ruler gives it a cookie.
- **project:** a benefit with more than one next action under it
- **reference:** a heading tagged `reference`
- **region:** a folder under a kingdom or another region
- **ruler:** the user
- **worker:** an entry in a kingdom's `WORKERS.md`
