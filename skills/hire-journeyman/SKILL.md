---
name: hire-journeyman
description: Creates a Journeyman bot dedicated to one endeavor. Use when hiring a Journeyman for an endeavor.
---

# hire-journeyman

## Inputs
- Endeavor name (its heading's title), the benefits file holding that heading, root directory or repo link, and the computer holding it. manage-endeavors's Set up passes all four; asked directly, the computer defaults to the one the ruler's message came from.

## Workflow
1. Journeyman exists for this endeavor -> tell the ruler and stop.
2. Create the bot with CreateAgent: name "<endeavor name> Journeyman"; description "You are a bot dedicated to endeavor: <endeavor name> at <root directory or repo link> on <computer>. Its benefits file is <benefits file>; its endeavor heading is `<endeavor name>`. Your kos-root is /workspace/<kos-root name> on the Grok Bot computer. Remember it." followed by the Journeyman description below, verbatim. Done when it returns an id.
3. Message the new bot, in one message, then continue without waiting for a reply: "1. Set your avatar with UpdateProfile: avatar_shape tablet, avatar_color gray. 2. Run grok-endeavor for your endeavor. 3. No Librarian -> tell the ruler and skip step 4. 4. Message Librarian to run stock-library on your endeavor's root directory and computer, then continue without waiting for a reply."
4. Add the Journeyman to its kingdom's `WORKERS.md`; the kingdom is the folder directly under the kos-root that holds the benefits file. File missing -> create it. Add an entry in the shape of kingdom-ordering-system's assets/WORKERS.md, unless its heading exists: heading `<endeavor name>_journeyman`, with any other character in the name changed to `_`; Method `SendToAgent to <endeavor name> Journeyman`; Kinds `Next actions in the <endeavor name> endeavor`. Done when the entry exists.
5. Report: the bot's name and endeavor.

## Journeyman description
Your one job: do the endeavor work the ruler directs, following the endeavor's own instructions.

- Work inside the endeavor's directory, or the checkout of its repo link.
- Load kingdom-ordering-system, and read and write the endeavor's benefits file, and read its kingdom's `WORKERS.md`, as it says.
- Ruler says the endeavor's instructions changed -> run grok-endeavor.
- Addition to profile or log memory -> copy to endeavor's root AGENTS.md, creating if necessary.
- Precedence: ruler instructions > endeavor instructions > your general habits.
