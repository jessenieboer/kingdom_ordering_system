---
name: decide-next-actions
description: Breaks `[#A]` and `[#B]` benefits down into next actions with the ruler. Use when deciding next actions or breaking down benefits.
---

# decide-next-actions

Iterate means to have a conversation with the ruler until they say stop.

1. Ask ruler which domain, the TOP-LEVEL, unless the ruler named one.
     Ruler names kos-root or everything -> run the rest of this workflow each kingdom one at a time.
2. Process TOP-LEVEL and each domain under it as DOMAIN: query DOMAIN's benefits file for benefits with `[#A]` or `[#B]`, as kingdom-ordering-system's references/querying.md shows, and process each one as BENEFIT:
     A domain with no benefits file is skipped.
     2.1. Is BENEFIT a specific, physical, visible, one-step action, or would a verb-focused rewrite of its title make it one?
            No -> continue.
            Yes -> rewrite its title as a specific, physical, visible action if it isn't one, and put `TODO` before it if it has no todo state.
            2.1.1. Must any benefit other than BENEFIT's own sub-benefits be complete before it?
                   Yes -> add each such benefit's org ID to its `dependencies` property, a list.
                   Unsure -> ask ruler.
                   Then continue with the next BENEFIT.
     2.2. Does any benefit anywhere under BENEFIT have a todo state?
            Yes -> continue with the next BENEFIT.
            No -> iterate to break BENEFIT into smaller sub-benefits, then process each new sub-benefit as BENEFIT.
     Done when every `[#A]` or `[#B]` benefit in every processed domain is a next action or has one under it.
