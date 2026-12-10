---
name: how-who-where-when
description: Breaks `[#A]` and `[#B]` benefits down into next actions, then assigns, tags, and schedules them, and creates endeavors with Journeymen. Use when writing next actions, assigning them to workers, scheduling, or starting an endeavor; not sending delegated next actions to workers (Courier).
---

# how-who-where-when

A next action has its nearest ancestor benefit's priority, unless the ruler gives it a cookie.

## Break down
Iterate means to have a conversation with the ruler until they say stop.

1. Query all domains for benefits with `[#A]` or `[#B]`, as kingdom-ordering-system shows. Process each one, and every benefit under it, as BENEFIT:
     1.1. Does BENEFIT have sub-benefits?
            Yes -> continue with the next BENEFIT.
            No -> continue.
     1.2. Is BENEFIT a specific, physical, visible, one-step action?
            Yes -> put `TODO` before its title if it has no todo state, and continue with the next BENEFIT.
            No -> iterate to break BENEFIT into smaller sub-benefits. Must any benefit, other than a new sub-benefit's own sub-benefits, be complete before it? Yes -> add each such benefit's org ID to its `dependencies` property, a list. Unsure -> ask ruler. Then process it as BENEFIT.
     Done when every benefit without sub-benefits under an `[#A]` or `[#B]` benefit is a next action.

## Assign and schedule
Starts when the ruler asks, after Break down, or on your daily routine.

Query each domain's benefits file, as kingdom-ordering-system's references/querying.md shows, for open next actions (`TODO`) with no worker tag, and move each, the NEXT ACTION, through the workflow one at a time. Done when no such next actions remain.

`#<ruler>` is `#` plus the ruler's name with only letters, digits, and underscores, like `#jesse_nieboer`. `#<worker>` is `#` plus the worker's `courier.md` heading.

1. Read the courier.md file in NEXT ACTION's kingdom if it exists. Is the ruler the best worker to do NEXT ACTION?
     Yes, or no courier.md -> tag `#<ruler>`.
     No -> tag `#<worker>`, and skip to step 4.
     Unsure -> ask ruler to choose from workers, and tag with the choice. A worker chosen -> skip to step 4.
2. Which physical context does the ruler need to do NEXT ACTION? Tag it as references/querying.md shows.
     Can't tell -> ask ruler.
3. Which energy context does the ruler need to do NEXT ACTION? Tag it as references/querying.md shows.
     Can't tell -> ask ruler.
4. Does NEXT ACTION have a date or a deadline?
     No -> continue.
     Yes -> Set a date, having the ruler fill in any arguments that aren't already provided.
     Unsure -> ask ruler.

## New endeavor
Starts when the ruler asks.
1. Ask the ruler whether the endeavor is a directory or a repo link. A directory -> ask whether it goes on their machine or under /workspace (reuse an existing one when it fits). Done when the ruler answers, or a fitting directory already exists.
2. Create the directory, or use the existing directory or repo link.
3. Set the `endeavor` property to it on the endeavor's heading: the benefit the ruler names, otherwise a new top-level heading in its domain's benefits file (ask the ruler for the domain and title). Done when the property is set.
4. Run hire-journeyman with the endeavor's title, that benefits file, the directory or link, and the computer holding it: the ruler's machine, or the Grok Bot computer for /workspace. Repo link -> the computer the ruler's message came from. Done when it returns an id.
