---
name: decide-next-actions
description: Breaks `[#A]` and `[#B]` benefits down into next actions with the ruler. Use when deciding next actions or breaking down benefits.
---

# decide-next-actions

Iterate means to have a conversation with the ruler until they say stop.

1. Ask ruler which domain, the TOP-LEVEL, unless the ruler named one.
     Ruler names kos-root or everything -> run the rest of this workflow each kingdom one at a time.
2. Process TOP-LEVEL and each domain under it as DOMAIN: query DOMAIN's benefits file for benefits with `[#A]` or `[#B]`, as kingdom-ordering-system shows, and process each one, and every benefit under it, as BENEFIT:
     A domain with no benefits file is skipped.
     2.1. Does BENEFIT have sub-benefits?
            Yes -> continue with the next BENEFIT.
            No -> continue.
     2.2. Is BENEFIT a specific, physical, visible, one-step action?
            Yes -> put `TODO` before its title if it has no todo state, and continue with the next BENEFIT.
            No -> iterate to break BENEFIT into smaller sub-benefits. Must any benefit, other than a new sub-benefit's own sub-benefits, be complete before it? Yes -> add each such benefit's org ID to its `dependencies` property, a list. Unsure -> ask ruler. Then process it as BENEFIT.
     Done when every benefit without sub-benefits under an `[#A]` or `[#B]` benefit in every processed domain is a next action.
