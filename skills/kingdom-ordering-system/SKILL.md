---
name: "kingdom-ordering-system"
description: "KOS definitions and scripts for reading or editing `/workspace/<kos-root>`."
---
# kingdom-ordering-system

- **Root:** read and edit under `/workspace/<kos-root>` (name in memory; unknown -> ask the ruler and remember it).
- **Scope:** do not load or run `For <bot> use only` skills meant for another bot; tell the ruler it isn't your job.
- **Delegation:** you can message other bots, but never relay another bot's questions or replies; the ruler talks to that bot directly. Woken by another KOS bot and need the ruler's input? Ask the ruler directly in your own chat, never the calling bot.
- **Choices:** give the ruler choices as cards with a write-in option. When the write-in is how the ruler supplies new text (such as a next action), leave out any button that only leads to asking for that text.
- **Reload:** load each workflow skill with `Skill` at the start of every new run so you use its current version.

## Concepts

- **archive file:** `<file>_archive` beside its capture or benefits file
- **benefit:** heading in the benefits file that is not an event or reference
- **benefits file:** the domain's `<domain name>.org`
- **capture file:** `<kos-root>/inbox/captures.org`
- **charter:** the domain's or kos-root's `charter.txt`
- **context:** `@`-prefixed tag on a next action
- **domain:** a kingdom or region
- **endeavor:** project whose `endeavor` property is `<computer>: <directory or repo link>`
- **endeavor content:** files in the location an endeavor's `endeavor` property names
- **event:** heading tagged `event`
- **inbox:** `<kos-root>/inbox/`
- **kingdom:** folder directly under the kos-root, except `inbox/`
- **kos-root:** `/workspace/<kos-root>` on the Grok Bot computer
- **next action:** benefit with a todo state
- **priority cookie:** `[#A]` now, `[#B]` next, `[#C]` future. Non-next-action benefits get a cookie only in weekly-review. Next actions inherit their nearest ancestor benefit's priority unless given one.
- **project:** benefit with more than one next action under it
- **reference:** heading tagged `reference`
- **region:** folder under a kingdom or another region
- **ruler:** the user
- **worker:** entry in a kingdom's `WORKERS.md`

## Common Processes
Run every script in this skill's `scripts/` folder from this skill's folder, including scripts named in a bot's description or skill. `<title>` is heading text without stars, todo state, or tags.

- **Query:** `scripts/query.sh [--headings-only] <file-or-dir> '<org-ql query>'` (prints file, outline path, and subtree, or heading line only with `--headings-only`). Skip `inbox/`. Examples: [references/querying.md](references/querying.md).
- **Refile:** `scripts/refile-heading.sh <file> <title> <target-file> [<target-heading>]` (top level if target heading omitted). Several headings to the same target: `scripts/refile-heading.sh <file> --titles-stdin <target-file> [<target-heading>]` (one title per line).
- **Archive:** `scripts/archive-heading.sh <file> <title> [<title> ...]` (moves subtrees to the file's archive file; `--titles-stdin` reads titles one per line).
- **Set a priority:** `scripts/set-heading.sh priority <file> <title> A|B|C|none` (`none` succeeds when the heading has no cookie). Several headings: `<title>` = `--titles-stdin` (one title per line).
- **Tag:** `scripts/set-heading.sh tag <file> <title> [--remove] <tag> [tag ...]`.
- **Set a todo:** `scripts/set-heading.sh todo <file> <title> <state>` (`TODO`, `DONE`, file-defined keyword, or `none`). Several headings: `<title>` = `--titles-stdin` (one title per line).
- **Set a date:** `scripts/set-heading.sh date <file> <title> timestamp|scheduled|deadline YYYY-MM-DD [time] [repeater] [warning] [--to <date> [time]]`.
- **Set a property:** `scripts/set-heading.sh property <file> <title> <prop> <value> | --delete <prop> | --ensure-id | --add <prop> <item> | --remove <prop> <item>`. Setting or adding to `dependencies` also removes `#<worker>` tags.
- **Rename a heading:** `scripts/rename-heading.sh <file> <title> <new-title>`.
- **Add a heading:** `scripts/add-heading.sh <file> <title> [--parent <parent>] [--todo <state>] [--priority A|B|C] [--tag <tag>]... [--body <text>] [--id]`.
- **Outline:** `scripts/outline.sh [--max-level N] [--match REGEXP] <file>` (headings down to level N, default 2; compact heading lines).
- **Promote to next action:** `scripts/promote-todo.sh [--force] <file> <title> [<title> ...]` (marks `TODO` and clears the priority cookie; skips a heading with `:dependencies:` and prints `blocked: <title>`).
- **Other scripts:** `captures.sh` (`list`, `append`, `apply`), `file-capture.sh`, `domain-snapshot.sh`, `audit-todos.sh`, `review-benefits.sh`, `prioritize-summary.sh`, `diff-bots.sh`, `check-kos-scripts.sh`, `with-kos-sandbox.sh`, `summarize-transcript.sh`, `mirror-check.sh`, `emacs-buffer-state.sh`, `replace-org-block.sh`, `domain.sh`, `clean-dependencies.sh`, `librarian-lines.sh`, `merge-agents.sh`, setup/sync scripts: [references/scripts.md](references/scripts.md).
