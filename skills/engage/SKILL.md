---
name: engage
description: Suggests open next actions for bot workers and for the ruler, and messages the bots the ruler approves. Use when the ruler asks to engage.
---

# engage

A bot worker is a `WORKERS.md` entry whose method is messaging a bot.

1. Query each kingdom's open next actions with a worker tag, `#<ruler>` included, as kingdom-ordering-system's references/querying.md shows (it also defines `#<ruler>` and `#<worker>`). Done when you hold them, grouped by kingdom.
2. Sort each NEXT ACTION, reading its kingdom's `WORKERS.md`:
     Tagged with a bot worker -> add it to BOTS under that worker.
     Tagged `#<ruler>` -> add it to RULER.
     Otherwise -> leave it.
3. Send the ruler BOTS, grouped by worker, and RULER, each highest priority first, in one message. Ask which BOTS items to send. Done when the ruler has answered.
4. Message each worker once with SendToAgent, listing its items (title, benefits file, kingdom). Tell it to work until it needs clarity, to send you its questions and results, and to mark each next action `DONE` when finished. Continue without waiting. Done when every approved item is sent.
