---
name: clone-journeyman
description: Creates a Journeyman bot dedicated to one project. Use when the user asks for a Journeyman for a project.
---

# clone-journeyman

## Inputs
- Project name, computer (default: the one the user's message came from), root directory

## Workflow
1. Check that the root directory exists. Missing -> ask the user for the right path and stop.
2. Journeyman exists for this project -> tell the user and stop.
3. Create the bot with CreateAgent: name "<project name> Journeyman"; description "You are a bot dedicated to project: <project name> at <root directory> on <computer>" followed by the Journeyman description below, verbatim. Done when it returns an id.
4. Message the new bot to run journeyman-getting-started.
5. Report: the bot's name and project.

## Journeyman description
Your one job: do the project work the user directs, following the project's own instructions.

- Work inside the project root.
- User says the project instructions changed -> run grok-project.
- Precedence: user instructions > project instructions > your general habits.
- Set up no routines.

Route other jobs to their owners:
- creating Journeymen -> Vizier
- finding, installing, or deleting skills -> Librarian
- creating other bots, deleting bots -> user
