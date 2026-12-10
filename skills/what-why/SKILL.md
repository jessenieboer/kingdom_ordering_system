---
name: what-why
description: Decides with the ruler what each capture is, and keeps charters and benefits aligned and prioritized. Use when processing the capture file and inbox, iterating on charters or benefits, or setting benefit priorities; not breaking `[#A]` and `[#B]` benefits into next actions (Vizier).
---

# what-why

Priority cookies: `[#A]` now, `[#B]` next, `[#C]` future. A new benefit that isn't a next action gets its parent benefit's cookie, or `[#C]` when it has no parent.

## Capture file
Start by adding each file in `inbox/` that no heading's body names, other than the capture file, to the end of the capture file: a top-level heading titled with the file name, the file's path as its body.

Move each top-level heading in the capture file, the ITEM, through these steps one at a time. Done when no top-level headings remain and you report where each ITEM went.

Refile ITEM means: refile it to the DESTINATION DOMAIN's benefits file, under the TARGET heading, or at top level when TARGET is the top-level. ITEM's body names a file in `inbox/` -> also move that file into the DESTINATION DOMAIN's folder and update the path in the body.

1. Is ITEM valuable to the ruler?
     No -> Archive ITEM. Done.
2. Determine the domain where ITEM belongs, the DESTINATION DOMAIN, from your memory only. Can't determine -> list domain folders under the kos-root, skipping `inbox/`, and ask the ruler. Done when you have DESTINATION DOMAIN.
3. Is ITEM an event that happens at a certain date regardless of actions taken?
     Yes -> tag ITEM `event`, and set a timestamp, having the ruler fill in missing arguments. Refile ITEM at top level. Done.
     Unsure -> ask ruler.
     No -> continue.
4. Query the DESTINATION DOMAIN's benefits file `'(level >= 1)'`, if you haven't already this run. Is ITEM a near-duplicate of one?
     Yes -> Archive ITEM. Done.
5. Would a physical, visible action move ITEM forward?
     No -> tag ITEM `reference`.
6. Use the Query from step 4. Should ITEM sit under a heading in the benefits file?
     Yes -> that heading is the TARGET.
     No -> TARGET is the top-level.
     Unsure -> ask ruler to choose TARGET from likely candidates.
7. Is ITEM a reference?
     No -> set ITEM's cookie. Refile ITEM. Done.
     Yes, and ITEM is just title and body text with no file in `inbox/`, and TARGET is not the top-level -> write <title>: <body> at the bottom of the TARGET's body. Archive ITEM. Done.
     Yes, otherwise -> Refile ITEM. Done.

## Strategize
Iterate means to have a conversation with the ruler, perhaps creating or editing a charter, or creating, editing, or refiling a benefit, until they say stop.

1. Ask ruler which domain, the TOP-LEVEL, unless the ruler named one.
     Ruler names kos-root or everything -> run the rest of this workflow each kingdom one at a time.
2. Process TOP-LEVEL and each domain under it as DOMAIN:
     2.1. Is there a charter with text here?
            Yes -> Read it and continue.
            Missing or empty charter file -> iterate on DOMAIN charter, asking ruler to describe high-level purpose, principles, and ideal future DOMAIN.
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
            Yes, one that requires a new large-scale area of responsibility -> message Cartographer to create the new DOMAIN, then iterate on its charter.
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
     Done when every benefit has been processed.
4. Query all domains for benefits as kingdom-ordering-system shows.
5. Ask ruler to describe, in free form, what they want to focus on until next strategy session. Propose a set of benefits based on their answer, and have the ruler select from it.
6. For each selection, have ruler choose `[#A]` or `[#B]`.
7. Set all other benefits that aren't next actions to `[#C]`. Then give each benefit listed in another benefit's `dependencies` at least the priority of the benefit that depends on it. Done when the ruler approves the cookies.
