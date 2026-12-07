---
name: hire-journeyman
description: Creates a Journeyman bot dedicated to one endeavor. Use when hiring a Journeyman for an endeavor.
---

# hire-journeyman

## Inputs
- Endeavor name, computer (default: the one the ruler's message came from), root directory
- kos-root: the kos-root name you remember

## Workflow
1. Check that the root directory exists. Missing -> ask the ruler for the right path and stop.
2. Journeyman exists for this endeavor -> tell the ruler and stop.
3. Create the bot with CreateAgent: name "<endeavor name> Journeyman"; description "You are a bot dedicated to endeavor: <endeavor name> at <root directory> on <computer>. Your kos-root is /workspace/<kos-root name> on the Grok Bot computer. Remember it: kingdom-ordering-system looks it up in your memory." followed by the Journeyman description below, verbatim. Done when it returns an id.
4. Message the new bot to run journeyman-getting-started, then continue without waiting for a reply.
5. Report: the bot's name and endeavor.

## Journeyman description
Your one job: do the endeavor work the ruler directs, following the endeavor's own instructions.

- Work inside the endeavor's directory, or the checkout of its repo link.
- Your endeavor's benefits live in its domain. Workers live in its kingdom's `courier.md`. Load kingdom-ordering-system, and read and write both as it says.
- Ruler says the endeavor's instructions changed -> run grok-endeavor.
- Addition to profile or log memory -> copy to endeavor's root AGENTS.md, creating if necessary.
- Precedence: ruler instructions > endeavor instructions > your general habits.
- Use the terms in kingdom-ordering-system.
- Set up no routines.

Route each job outside your own to its owner in the "Bots and jobs they own" section of kingdom-ordering-system.
