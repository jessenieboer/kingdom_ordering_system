---
name: brain-transplant
description: Recreates a bot from the latest repo description after the ruler deletes it, restoring its memory and routines. Use when transplanting a bot, or when recreating a bot from the repo without losing its memory or routines.
---

# brain-transplant

The source description is the bot's noweb description block in `bots/grok_bots.org` in the kingdom_ordering_system endeavor. Path unknown -> ask the ruler. A Journeyman's name and description follow hire-journeyman; take the filled inputs from the dump.

Shared user memory is not tied to the bot and survives deletion, so do not dump or restore it. Write each other fact back with UpdateMemory: use its type when UpdateMemory accepts it; otherwise use the closest writable type, `user_profile` if the fact is about the ruler, `behavior` if it is a standing convention, `workstream` if it is about this endeavor or a dated log, otherwise `world`.

Recreate each dumped routine from its saved definition. A routine with that name already exists -> update it from the dump, do not create a second one. Do not run the description's first-run routine setup. Routine writes may raise approval cards for the ruler.

1. Ask the ruler which bot, unless they named one. You are Engineer and the bot is Engineer -> message Bootstrapper to run this skill for Engineer, and stop. Done when you have a name, or when you are Engineer and Bootstrapper has the job.
2. Message the bot to RecallMemory every fact it holds, including library files, skipping shared user memory, and to ListRoutines and read each routine's full saved definition with UpdateRoutine get (name, prompt, trigger or schedule, timing, deliverTo, expiry). Also include the bot's name and description. Write facts, routines, name, and description to `/tmp/brain-transplant-<bot>-<YYYYMMDD-HHMMSS>.md` on the Grok Bot computer, one fact or routine per block, each headed by its type or `routine`. Then reply with the path and a count per type, including routines. Done when that file exists and the counts match the blocks in it.
3. Tell the ruler: delete <bot> in the app (bot deletion is the ruler's). Say what will not come back: channels, plugins, and the old agent id. Avatar will be set from the repo after recreate. Memory and routines will be restored. Restoring routines may raise approval cards for you before the transplant finishes. Done when the ruler says the bot is deleted.
4. Recreate the bot. The bot is a Journeyman -> CreateAgent with the name and description hire-journeyman uses, filling its inputs from the name and description in the dump. Otherwise -> read the source description from the repo. CreateAgent with the bot's name and that description, verbatim. Done when it returns an id. Then message the new bot to set its avatar with UpdateProfile from the shape and color in the repo, if those blocks exist.
5. Message the new bot to UpdateMemory each dumped fact as the opening rule says, then to recreate each dumped routine, updating any same-name routine already present. Then RecallMemory and ListRoutines to confirm. Done when every dumped fact and routine is present in the new bot, or you have told the ruler which ones are missing. Then tell the ruler the new id, how many facts and routines were restored, and which fact types were remapped.
