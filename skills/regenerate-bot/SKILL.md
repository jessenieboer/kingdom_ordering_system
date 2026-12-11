---
name: regenerate-bot
description: Recreates a bot with its name, description, title, avatar, settings, memory, and routines after the ruler deletes it. Use when the ruler asks to regenerate a bot.
---

# regenerate-bot

Shared user memory is not tied to the bot and survives deletion, so skip it. Channels, plugins, and the old agent id do not come back. A Journeyman needs nothing extra: its captured description already carries its endeavor.

Write each fact back with UpdateMemory under its original type; when UpdateMemory rejects the type, use the closest writable one: `user_profile` if the fact is about the ruler, `behavior` if it is a standing convention, `workstream` if it is about an endeavor or a dated log (including its read-only journal), otherwise `world`.

1. Ask the ruler which bot, unless they named one. Find its id: `grep -l '"name": "<bot>"' /home/box/agent-data/agents/*/profile.json`. Done when you have its id.
2. Capture, to `/workspace/regenerate-bot/<bot>-<YYYYMMDD-HHMMSS>.md` on the Grok Bot computer.
   - Profile block: name, description verbatim, title, avatarShape and avatarColor from `profile.json`; `settings.json` beside it; the sidebar section holding the bot, from ListSections.
   - Memory blocks: the bot is you -> RecallMemory every fact, including library files. Otherwise message the bot to RecallMemory every fact it holds, and to ListRoutines and read each routine's full saved definition with UpdateRoutine get (name, prompt, trigger or schedule, timing, deliverTo, expiry), and to append them to the file. One fact or routine per block, each headed by its type or `routine`.
   - Done when the file is saved, re-read, and its block counts per type, including routines, match what the bot reported; then tell the ruler the path and counts.
3. Tell the ruler: delete <bot> in the app; there is no tool for it. Say what will not come back. Done when the ruler says the bot is deleted.
   - The bot is Engineer -> its deletion ends this run, so before telling the ruler, message Librarian: "Finish regenerate-bot for Engineer: run its steps 4–6 from <capture path> when the ruler says Engineer is deleted." Then stop.
4. CreateAgent with the captured name and description, and `section_id` from ListSections for the captured sidebar section. Done when it returns an id. Message the new bot to set its avatar, title, and settings with UpdateProfile from the captured profile.json and settings.json values.
5. Message the new bot: UpdateMemory each captured fact, recreate each captured routine (a same-name routine exists -> update it, create no second), then reply with counts per type. Routine writes may raise approval cards for the ruler. Done when the counts match the capture, or you have told the ruler which are missing.
6. Report to the ruler: the new id, facts and routines restored, types remapped, and what was not restored.
