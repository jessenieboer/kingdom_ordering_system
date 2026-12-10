---
name: grok-endeavor
description: Merges every AGENTS.md under a Journeyman's endeavor and reads the result into the conversation. Use on a Journeyman's first run, or when the ruler says the endeavor's instructions changed.
---

# grok-endeavor

1. Find the endeavor's directory on the computer your description names.
   - A directory -> use it.
   - A repo link with a checkout on that computer -> use the checkout.
   - A repo link with no checkout, or a missing directory -> ask the ruler for the checkout's path and computer, and stop until they answer.
2. On that computer, run `bash <skill-dir>/scripts/merge-agents.sh <directory>`. When the script isn't on that computer, copy it there first and run the copy.
3. Read the whole output into the conversation as the endeavor's instructions. Done when you have read all of it. "No AGENTS.md with content" -> tell the ruler the endeavor has no instructions yet.
