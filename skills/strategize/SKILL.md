---
name: strategize
description: Iterates with the ruler on domain charters, dreams, and goals, and sets goal priorities. Use when strategizing.
---

# strategize

Load kingdom-ordering-system.

## Workflow
Iterate means to have a conversation with the ruler, perhaps creating or editing a charter, or creating, editing, or refiling a goal, until they say stop.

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
     3.2. Query the DOMAIN's benefits file for all goals. For each GOAL:
            3.2.1. Does GOAL support either its parent goal, or, if no parent, the DOMAIN charter?
                  Yes -> continue.
                  No, but it fits under another goal or domain -> ask ruler if they want to refile.
                    Yes -> refile it there.
                    No -> iterate on GOAL.
                  No -> iterate on GOAL.
                  Unsure -> ask ruler.
            3.2.2. Must any goal, other than GOAL's subgoals, be complete before GOAL?
                  No -> continue.
                  Yes -> add each such goal's org ID to GOAL's `dependencies` property, a list.
                  Unsure -> ask ruler.
            3.2.3. Is GOAL specific and possible to complete in the next 1-2 years, assuming dependencies are complete?
                  Yes -> continue.
                  No -> iterate to create smaller and/or more specific subgoals.
     Done when every goal has been processed, supports its parent or the domain charter, and can be completed in 1-2 years or has subgoals.
4. Query all domains for goals and dreams as kingdom-ordering-system shows.
5. Ask ruler to describe, in free form, what they want to focus on until next strategy session. Propose a set of goals and dreams based on their answer, and have the ruler select from it.
6. For each selection, have ruler choose priority: `[#A]` now, `[#B]` next. If a dream got a cookie, remove the `dream` tag.
7. Set all other goals to `[#C]` future. Then give each goal listed in another goal's `dependencies` at least the cookie of the goal that depends on it. Done when the ruler approves the cookies, each selected goal is `[#A]` or `[#B]`, every dependency has at least the cookie of the goal that depends on it, and every other goal is `[#C]`.
