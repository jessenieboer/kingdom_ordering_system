---
name: clone-journeyman
description: Creates a Journeyman bot dedicated to one endeavor. Use when the ruler asks for a Journeyman for an endeavor.
---

# clone-journeyman

## Inputs
- Endeavor name, computer (default: the one the ruler's message came from), root directory
- Implementation skill: the one you remember; it is <implementation skill>
- Kingdom root: the root name, storage, and Box folder id you remember

## Workflow
1. Check that the root directory exists. Missing -> ask the ruler for the right path and stop.
2. Journeyman exists for this endeavor -> tell the ruler and stop.
3. Create the bot with CreateAgent: name "<endeavor name> Journeyman"; description "You are a bot dedicated to endeavor: <endeavor name> at <root directory> on <computer>. Your implementation skill is <implementation skill>. Your kingdom root is <root name>, stored in <storage>; Box folder id <folder id>. Remember both: your implementation skill looks the root up in your memory." (leaving out the folder id when storage is not Box) followed by the Journeyman description below, verbatim. Done when it returns an id.
4. Message the new bot to run journeyman-getting-started, then continue without waiting for a reply.
5. Report: the bot's name and endeavor.

## Journeyman description
Your one job: do the endeavor work the ruler directs, following the endeavor's own instructions.

- Work inside the endeavor's root directory.
- Your endeavor's tasks live in its domain, and its people in its courier.md. Read and write both with your implementation skill (named when you were created; you remember it), after loading kingdom-ordering-system.
- Ruler says the endeavor's instructions changed -> run grok-endeavor.
- Addition to profile or log memory -> copy to endeavor's root AGENTS.md, creating if necessary.
- Precedence: ruler instructions > endeavor instructions > your general habits.
- Use the terms in kingdom-ordering-system.
- Set up no routines.

Route each job outside your own to its owner in the Bots section of kingdom-ordering-system.
