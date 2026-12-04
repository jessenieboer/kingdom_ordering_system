---
name: process-capture-file
description: Processes each heading in the capture file into the right domain. Use when processing the capture file.
---

# process-capture-file

Load kingdom-ordering-system.

## Workflow
Read the capture file and move each top-level heading, the ITEM, through the workflow one at a time. Done when there are no more top-level headings and you report a summary of where ITEMs went.

When you ask the ruler, Done when they answer. Refile ITEM means: refile it to the DESTINATION DOMAIN's benefit file, under the TARGET heading, or at top level when TARGET is the top-level.

1. Is ITEM valuable to the ruler?
     No -> Archive ITEM. Done.
2. Determine the domain where ITEM belongs, the DESTINATION DOMAIN, from your memory only. Can't determine -> list domain folders under the kos-root, skipping `inbox/`, and ask the ruler. Done when you have DESTINATION DOMAIN.
3. Is ITEM an event that happens at a certain date regardless of actions taken?
     Yes -> set a timestamp, having the ruler fill in missing arguments. Refile ITEM to the DESTINATION DOMAIN's benefit file at top level. Done.
     Unsure -> ask ruler.
     No -> continue.
4. Query the DESTINATION DOMAIN's benefit file `'(level >= 1)'`, if you haven't already this processing run. Is ITEM a near-duplicate of one?
     Yes -> Archive ITEM. Done.
5. Use the Query from step 4. A: would a physical, visible action move ITEM forward? and B: does it contribute to a goal?
     Yes to both -> ACTIONABLE, continue.
     No to A -> REFERENCE, tag as `reference`, continue.
     Yes to A, no to B -> DREAM, tag as `dream`, continue.
6. Use the Query from step 4. Should ITEM sit under a heading in the benefit file?
     Yes -> that heading is the TARGET.
     No -> TARGET is the top-level.
     Unsure -> ask ruler to choose TARGET from likely candidates.
7. Is ITEM a REFERENCE or DREAM?
     No -> continue.
     REFERENCE, and ITEM is just title and body text, and TARGET is not the top-level -> write <title>: <body> at the bottom of the TARGET's body. Archive ITEM. Done.
     DREAM, or TARGET is the top-level, or ITEM contains subheadings -> Refile ITEM. Done.
8. What is the NEXT ACTION, the physical, visible, one-step action that moves ITEM toward completion?
     ITEM is itself the NEXT ACTION -> put `TODO` before its title.
     NEXT ACTION is obvious -> add `TODO <new verb-based phrase>` as a child heading.
     Otherwise -> ask ruler to choose from verb-based phrases, add `TODO <response>` as a child heading.
9. Does NEXT ACTION have a deadline?
     No -> continue.
     Yes -> set a deadline, having the ruler fill in any arguments that aren't already provided. Refile ITEM. Done.
     Unsure -> ask ruler.
10. Refile ITEM. Done.
