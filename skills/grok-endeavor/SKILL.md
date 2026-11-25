---
name: grok-endeavor
description: Reads an endeavor's AGENTS.md files into context. Use at the start of endeavor work, when the user says the endeavor's instructions changed, or when they have dropped out of context.
---

# grok-endeavor

## Inputs
- Endeavor root directory and computer, from the first line of the Journeyman bot's description.

## Workflow
1. Find every AGENTS.md under the root, skipping .git and dependency or build folders such as .devenv, .direnv, node_modules, vendor, .venv, dist, build and target.
2. Read each one in full, root first. Done when every file found is read. None -> tell the user and work from their directions alone.
3. Report: one line listing the files read.
