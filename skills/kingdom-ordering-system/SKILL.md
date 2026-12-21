---
name: kingdom-ordering-system
description: Look up a KOS term, read or write files under `/workspace/<kos-root>`
---

# kingdom-ordering-system
 
Read and edit the files under the kos-root; its name is in your memory; unknown -> ask the ruler and remember it. Do not load or run skills that say `For <bot> use only` if you are not the named bot. You can message other bots, but do not pass back another bot's reply, the ruler will talk to that bot directly. When giving the ruler a choice, use cards with an option to write-in an answer.

## Implementation of concepts

- **archive file:** `<file>_archive` beside its capture file or benefits file
- **benefit:** a heading in the benefits file that's not an event or reference
- **benefits file:** the domain's `<domain name>.org`
- **capture file:** `<kos-root>/inbox/captures.org`
- **charter:** the domain's or kos-root's `charter.txt`
- **context:** a tag starting with `@` on a next action
- **domain:** a kingdom or region
- **endeavor:** a project whose `endeavor` property is `<computer>: <directory or repo link>`
- **endeavor content:** the files relevant to an endeavor, contained in the location the `endeavor` property points at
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

## Common Processes
Run every script in this skill's `scripts/` folder from this skill's folder, including one a bot's own description or skill names. A `<title>` is the heading text without stars, todo state, or tags.

- **Query:** print each matching heading's file, outline path, and subtree: `scripts/query.sh <file-or-dir> '<org-ql query>'`. Skip `inbox/`: captures are not kingdom content until refiled. Examples: [references/querying.md](references/querying.md).
- **Refile:** move one heading's subtree to the target file, under the target heading or at top level: `scripts/refile-heading.sh <file> <title> <target-file> [<target-heading>]`.
- **Archive:** move one heading's subtree into its file's archive file: `scripts/archive-heading.sh <file> <title>`.
- **Set a priority:** set one heading's priority cookie to `A`, `B`, or `C`, or `none` to clear it: `scripts/set-priority.sh <file> <title> <priority>`.
- **Tag:** add one tag to one heading, or remove it with `--remove`: `scripts/set-tag.sh <file> <title> [--remove] <tag>`.
- **Set a todo:** set or clear one heading's todo state; STATE is a todo keyword the file defines (TODO or DONE by default), or `none`: `scripts/set-todo.sh <file> <title> <state>`.
- **Set a date:** put a timestamp, scheduled date, or deadline on one heading; TYPE is `timestamp`, `scheduled`, or `deadline`, DATE is YYYY-MM-DD: `scripts/set-date.sh <file> <title> <type> <date> [time] [repeater] [warning] [--to <date> [time]]`.
- **Other scripts:** usage of each other script in scripts/: [references/scripts.md](references/scripts.md).
- **grok-kos:** read every domain's charter under `<kos-root>` (skipping `inbox/`), and update your memory with each domain and a brief summary of its charter. Done when your memory holds a summary for each current domain and none for a domain that no longer exists.
