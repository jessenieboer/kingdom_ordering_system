---
name: kingdom-ordering-system
description: Kingdom ordering system (KOS): which bot owns each job and where kingdom content lives. Use for routing a job, for a KOS term, or before reading or writing kingdom content.
---

# kingdom-ordering-system

Kingdom content is org, md, and text files under `/workspace/<root>` on the Grok Bot computer, the single source of truth. Read and edit them in place. The root's name is in your memory; unknown -> ask the ruler and remember it. 

## Bots and Jobs

- **KOS Bootstrapper:** Setup: creates the other bots except Journeymen, stocks the shared skills, and lays out the ruler's kingdoms.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Scribe:** Capture, Clarify, and Organize: puts input from a worker into the inbox, and clarifies and organizes items that need no ruler decision.
- **Courier:** Messages: sends messages to, and receives messages from, destinations outside the KOS bots and files, including delegated tasks to their workers, and keeps `courier.md` entries current.
- **Vizier:** Clarify, Organize, Reflect, and New Endeavor: clarifies items that need a ruler decision with the ruler and organizes them, starts endeavors, and reflects with the ruler in the weekly review.
- **Strategist:** Strategy: iterates with the ruler on vision, dreams, goals, and strategies.
- **Doctor:** Bot Health: reads the bots' transcripts, diagnoses friction, confusion, and inefficiency, and prescribes fixes.
- **Journeyman:** Endeavor Work: its endeavor's work, including edits to files in it.

## Content

### Hierarchy

```
<root>/
  inbox/captures.md
  <kingdom>/
    <kingdom>.org
    courier.md
    strategy.md
    vision.txt
    <region>/
      <region>.org
      courier.md
      strategy.md
      vision.txt
      <region>/...             regions nest
```

### KOS terms

Conceptual definitions: [references/GLOSSARY.md](references/GLOSSARY.md).

Implementation:
- **benefit:** a heading in `<domain name>.org` with nonempty `intent` property
- **capture file:** `<root>/inbox/captures.md`
- **domain:** a kingdom or region.
- **dream:** benefit with property `intent` `maybe`.
- **endeavor:** project with nonempty `endeavor` property, whose value is a directory or repo link
- **goal:** benefit with property `intent` `yes`.
- **kingdom:** a folder directly under the root, except for `inbox/`.
- **inbox:** `<root>/inbox/`
- **project:** a subtree containing > 1 task; heading is the benefit it aims at
- **region:** a folder under a kingdom or another region.
- **ruler:** the user
- **strategy:** the plan in the domain's `strategy.md`
- **task:** heading with no `intent` property or `endeavor` property, or a checkbox. 
- **vision:** `vision.txt`.
- **worker:** an entry in that domain's `courier.md` and a tag prefixed with `#` in `<domain name>.org`
