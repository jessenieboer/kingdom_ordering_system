---
name: grok-project
description: Reads a project's AGENTS.md files into the conversation. Use once at the start, when users says project instructions changed, and again whenever project instructions are no longer in context.
---

# grok-project

## Inputs
- Project root and computer, from the first line of the Journeyman bot's description.

## Workflow
1. Find every AGENTS.md under the root, skipping .git and dependency or build folders such as .devenv, .direnv, node_modules, vendor, .venv, dist, build and target.
2. Read each one into the conversation, root first. None -> tell the user and work from their directions alone.
3. Report: one line listing the files read.
