---
name: kingdom-ordering-system
description: Kingdom ordering system (KOS): which bots own each job, and the shared artifacts and terms. Use for routing jobs, for KOS terms, or before reading or writing kingdom content.
---

# kingdom-ordering-system

## Basic Concepts

Rulers are users with authority. Workers are rulers and bots. Endeavors are for larger goals that require repos or persistent local files.

Any KOS term not defined here -> [references/GLOSSARY.md](references/GLOSSARY.md).

## Bots and Jobs

- **KOS Bootstrapper:** Setup: creates the other bots except Journeymen, stocks the shared skills, and lays out the ruler's domains.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Scribe:** Capture and Clarify: puts input from a worker into the KOS Inbox; processes captured input until it needs a decision from a ruler.
- **Courier:** Messages: sends messages to, and receives messages from, destinations outside the KOS bots and files
- **Vizier:** Clarify, Organize, and Reflect: Clarify captured input when ruler decisions are needed. Organize by writing tasks, starting endeavors, delegating, and adding context. Reflect with ruler in the weekly review.
- **Strategist:** Strategy: iterates with ruler on vision, dreams, goals, and strategies.
- **Doctor:** Bot Health: reads the bots' transcripts, diagnoses friction, confusion, and inefficiency, and prescribes fixes.
- **Journeyman:** Endeavor Work: its endeavor's work, including edits to files in it.

## Content

- **Hierarchy:** kingdoms are domains directly underneath the ruler-specified top-level container; regions are domains underneath kingdoms and other regions.
- **KOS Inbox:** the one place where all captured input goes, shared by all the ruler's kingdoms.
- **Domain content:** vision, dreams, goals, strategy, tasks
- **Endeavor content:** one local directory or repo per endeavor, on the ruler's machine or the Grok Bot computer, holding the endeavor's files

## Implementation

This skill requires one paired implementation skill to map these concepts, jobs, and content to storage. Load it when you read or write kingdom content; it's in your memory:

- kos-griply: griply.app; not operational yet
- kos-org: org files in Box.com or on the Grok Bot computer
