---
name: process-capture-file
description: Processes each heading in the capture file into the right domain. Use when emptying the capture file, or when asked to process captured items.
---

# process-capture-file

Load kingdom-ordering-system for terms, file locations, and its Common Processes scripts (Archive, Refile, and Set a date).

## Input
- the capture file

## Workflow
  Read the capture file and move each top-level heading, the ITEM, through the workflow one at time. Done when there are no more top-level headings.

1. Could ITEM valuable to the ruler?
     No -> Archive ITEM. Done.
2. Determine DESTINATION DOMAIN from your memory. Can't determine -> list folders under the kos-root and ask the ruler.
3. Is ITEM an event that happens at certain date regardless of actions taken?
     Yes -> set a date, having the ruler fill in any arguments that aren't already provided. Refile to benefits file in DESTINATION DOMAIN. Done.
     Unsure -> ask ruler.
     No -> continue.
4. A: would a physical, visible action move the item forward? and B: does it contribute to a goal named in the DESTINATION DOMAIN's strategy document?
     Yes to both -> ACTIONABLE, continue.
     Yes to A, no to B -> DREAM, set property `intent` to `maybe`, continue.
     No to A -> REFERENCE, tag as `reference`, continue.
5. Read the DESTINATION DOMAIN's benefit file if you haven't already this processing run. Is ITEM a duplicate?
     Yes -> Archive ITEM. Done.
6. Should ITEM sit under a headline in the benefit file?
     Yes -> that headline is the TARGET.
     No -> TARGET is the top-level.
     Unsure -> ask ruler to choose TARGET from likely candidates.
7. Is ITEM a REFERENCE or DREAM?
     No -> continue
     Yes, and ITEM is just title and body text -> write <title>: <body> at the bottom of the TARGET's body. Archive ITEM. Done.
     Yes, and TARGET is the top-level, or ITEM contains subheadings -> Refile ITEM at TARGET. Done.
8. What is the NEXT ACTION, the physical, visible, one-step action that moves ITEM toward completion?
     ITEM is itself the NEXT ACTION -> put `TODO` before its title.
     NEXT ACTION is obvious -> add `TODO <new verb-based phrase>` as a child heading.
     Otherwise -> Ask ruler to choose from verb-based phrases, add `TODO <response>` as a child heading.
9. Should NEXT ACTION go on the calendar?
     No -> continue
     Yes  -> set a date, having the ruler fill in any arguments that aren't already provided. Refile ITEM to TARGET. Done.
     Unsure -> ask ruler.
10. Refile ITEM at TARGET. Done.
