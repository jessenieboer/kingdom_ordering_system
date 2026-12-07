---
name: strategize
description: Iterates with the ruler on domain charters, dreams, and benefits, sets benefit priorities, and breaks `[#A]` and `[#B]` benefits down into next actions. Use when strategizing.
---

# strategize

Load kingdom-ordering-system.

## Workflow
Iterate means to have a conversation with the ruler, perhaps creating or editing a charter, or creating, editing, or refiling a benefit, until they say stop. Give each new benefit that isn't a next action its parent benefit's cookie, or `[#C]` if it has no parent benefit.

1. Ask ruler which domain, the TOP-LEVEL, unless the ruler named one.
     Ruler names kos-root or everything -> run the rest of this workflow each kingdom one at a time.
2. Process TOP-LEVEL and each domain under it as DOMAIN:
     2.1. Is there a charter here?
            Yes -> Read it and continue.
            Missing charter file -> iterate on DOMAIN charter, asking ruler to describe high-level purpose, principles, and ideal future DOMAIN.
     2.2. Does DOMAIN have SUBDOMAINS?
            No -> skip to 2.4.
            Yes -> continue.
     2.3. Read all SUBDOMAIN charters. Does each support the DOMAIN charter?
            Yes -> continue.
            No -> iterate on DOMAIN and SUBDOMAIN charters.
            Unsure -> ask ruler.
     2.4. Does the DOMAIN charter have a support gap?
            No -> continue.
            Yes, one that could be filled by a current SUBDOMAIN -> iterate that SUBDOMAIN's charter.
            Yes, one that requires a new large-scale area of responsibility -> iterate on a new DOMAIN.
            Unsure -> ask ruler.
     Done when all domains under and including TOP-LEVEL are processed and have charters.
3. Process TOP-LEVEL and each domain under it as DOMAIN:
     3.1. Is there a benefits file here?
            No -> continue with the next domain.
            Yes -> continue.
     3.2. Query the DOMAIN's benefits file for all benefits. For each BENEFIT:
            3.2.1. Does BENEFIT support either its parent benefit, or, if no parent, the DOMAIN charter?
                  Yes -> continue.
                  No, but it fits under another benefit or domain -> ask ruler if they want to refile.
                    Yes -> refile it there.
                    No -> iterate on BENEFIT.
                  No -> iterate on BENEFIT.
                  Unsure -> ask ruler.
            3.2.2. Must any benefit, other than BENEFIT's sub-benefits, be complete before BENEFIT?
                  No -> continue.
                  Yes -> add each such benefit's org ID to BENEFIT's `dependencies` property, a list.
                  Unsure -> ask ruler.
            3.2.3. Is BENEFIT specific and possible to complete in the next 1-2 years, assuming dependencies are complete?
                  Yes -> continue.
                  No -> iterate to create smaller and/or more specific sub-benefits.
     Done when every benefit has been processed, supports its parent or the domain charter, and can be completed in 1-2 years or has sub-benefits.
4. Query all domains for benefits and dreams as kingdom-ordering-system shows.
5. Ask ruler to describe, in free form, what they want to focus on until next strategy session. Propose a set of benefits and dreams based on their answer, and have the ruler select from it.
6. For each selection, have ruler choose priority: `[#A]` now, `[#B]` next. If a dream got a cookie, remove the `dream` tag.
7. Set all other benefits that aren't next actions to `[#C]` future. Then give each benefit listed in another benefit's `dependencies` at least the priority of the benefit that depends on it. Done when the ruler approves the cookies, each selected benefit is `[#A]` or `[#B]`, every dependency has at least the priority of the benefit that depends on it, and every other benefit that isn't a next action is `[#C]`.
8. Query all domains for benefits with `[#A]` or `[#B]`, as kingdom-ordering-system shows. Process each one, and every benefit under it, as BENEFIT:
     8.1. Does BENEFIT have sub-benefits?
            Yes -> continue with the next BENEFIT.
            No -> continue.
     8.2. Is BENEFIT a specific, physical, visible, one-step action?
            Yes -> put `TODO` before its title if it has no todo state, and continue with the next BENEFIT.
            No -> iterate to break BENEFIT into smaller sub-benefits. Run 3.2.1 and 3.2.2 on each new one, then process it as BENEFIT.
     Done when every benefit without sub-benefits under an `[#A]` or `[#B]` benefit is a next action.
