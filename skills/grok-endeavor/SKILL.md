---
name: "grok-endeavor"
description: "For Journeyman use only. Loads every AGENTS.md under the endeavor via merge-agents.sh. Use on first run or when endeavor instructions change."
---
# grok-endeavor

1. Resolve the endeavor directory on the computer in your description: use the directory, or the repo's checkout there. Missing directory or repo with no checkout -> ask the ruler for path and computer, and stop until answered.
2. Run `merge-agents.sh <directory>` on that computer if it is on `PATH`; otherwise run kingdom-ordering-system's `scripts/merge-agents.sh` there by copying it over or passing it via `ssh`/heredoc, without reconstructing it from memory.
3. Read the entire output as the endeavor's instructions. `"No AGENTS.md with content"` -> tell the ruler the endeavor has no instructions yet.
