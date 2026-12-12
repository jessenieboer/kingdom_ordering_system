---
name: process-capture-file
description: Decides with the ruler what each capture is, and refiles or archives it. Use when processing the capture file.
---

# process-capture-file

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
     Yes, and ITEM is just title and body text with no file in `inbox/`, and TARGET is not the top-level -> write <title>: <body> at the bottom of the TARGET's body. Archive ITEM. Done.
     Otherwise -> Refile ITEM without a priority cookie; cookies are set only in `strategize`. Done.
