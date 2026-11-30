---
name: kingdom-ordering-system
description: Kingdom ordering system (KOS): which bot owns each job, how each job runs, and where kingdom content lives. Use for routing a job, for a KOS term, or before reading or writing kingdom content.
---

# kingdom-ordering-system

Kingdom content is org and text files under `/workspace/<root>` on the Grok Bot computer, the single source of truth. Read and edit them in place; a write is done when the edit reads back. The root's name is in your memory; unknown -> ask the ruler and remember it. Box and Griply sync processes come later.

Any KOS term not defined here: [references/GLOSSARY.md](references/GLOSSARY.md). Searching across a kingdom (every goal, every `@errands` task, open delegated tasks): [references/querying.md](references/querying.md).

## Bots and Jobs

- **KOS Bootstrapper:** Setup: creates the other bots except Journeymen, stocks the shared skills, and lays out the ruler's kingdoms.
- **Librarian:** Skills: finds, stocks, updates, and deletes skills in the shared library.
- **Scribe:** Capture, Clarify (Scribe), and Organize: puts input from a worker into the KOS Inbox, and clarifies and organizes items that need no ruler decision.
- **Courier:** Messages: sends messages to, and receives messages from, destinations outside the KOS bots and files, including delegated tasks to their workers, and keeps `courier.md` entries current.
- **Vizier:** Clarify (Vizier), Organize, Reflect, and New endeavor: clarifies items that need a ruler decision with the ruler and organizes them, starts endeavors, and reflects with the ruler in the weekly review.
- **Strategist:** Strategy: iterates with the ruler on vision, dreams, goals, and strategies.
- **Doctor:** Bot Health: reads the bots' transcripts, diagnoses friction, confusion, and inefficiency, and prescribes fixes.
- **Journeyman:** Endeavor Work: its endeavor's work, including edits to files in it.

Capture, Clarify, Organize, and Reflect follow GTD.

## Content

### Hierarchy: folders under the root

The root is the ruler-specified top-level container, `/workspace/<root>`.

```
<root>/
  inbox/captures.md
  courier.md
  <kingdom>/
    <kingdom>.org
    osgm.md
    vision.txt
    <region>/
      <region>.org
      osgm.md
      vision.txt
      <region>/...             regions nest
```

- **kingdom:** a folder directly under the root, beside `inbox`.
- **region:** a folder under a kingdom or another region.
- **domain:** any kingdom or region. Its content is the three files below, named after its folder.

### KOS Inbox: `<root>/inbox/captures.md`

The ruler's, shared by all kingdoms. One section per item, oldest first, in the shape of [assets/captures.md](assets/captures.md). The first capture creates the file.

### Workers: `<root>/courier.md` (_provisional_)

The ruler's workers, one `## <tag>` entry each in the shape of [assets/courier.md](assets/courier.md). A worker's tag is their name in lowercase with spaces as `_` (`aemelia`). Setup writes it; a worker named later gets an entry when first delegated to.

### Domain content: `vision.txt`, `<domain name>.org`, `osgm.md`

- **vision:** `vision.txt`, free-form text; rewrite it whole.
- **benefits:** top-level headings in `<domain name>.org`, each a noun phrase with a `:PROPERTIES:` drawer holding `intent`, and the "why" as text below the drawer. TODO: whether a top-level heading lacking `intent` is a benefit missing it or a standalone task.
- **dreams:** benefits with `intent` `maybe`. Commit to a dream by changing its `intent` to `yes`.
- **goals:** benefits with `intent` `yes`. A goal can have subgoals: headings with `intent` `yes` directly under it.
- **strategy:** the Strategies in `osgm.md`, the S of the domain's OGSM plan, in the shape of [assets/osgm.md](assets/osgm.md). Its Objectives (the benefits) and Goals are copied from `<domain name>.org`, their source of truth; Strategies and Measures live only in `osgm.md`.
- **tasks:** the remaining headings, and `- [ ]` checkboxes, under a goal, dream, endeavor, or task. Each starts with a verb and carries its `@` context tag, the worker's tag when delegated, and a `DEADLINE:` or `SCHEDULED:` date when it has one. A heading's checkboxes are its steps.
  - **Complete a task** (_provisional_): tick a checkbox to `- [X]`; put `DONE` before a heading task's title.
  - TODO: task state beyond done (next action, waiting for); how a task serves a benefit in another domain, since links are by nesting.
- TODO: any file header (`#+title:`, `#+TAGS:`).

```org
* Calm, uncluttered home
:PROPERTIES:
:intent:   yes
:END:
Why: less time lost looking for things.
** Clutter-free garage
:PROPERTIES:
:intent:   yes
:END:
*** Garage cleanup
:PROPERTIES:
:endeavor: laptop:~/garage-cleanup
:END:
**** Clear the garage                                   :aemelia:
- [ ] donate old paint
- [X] sort shelves
**** Haul boxes to the dump                             :@errands:
DEADLINE: <2026-12-12 Sat>
***** Borrow a truck
*** Measure the garage for shelving                     :@home:
* Sailboat
:PROPERTIES:
:intent:   maybe
:END:
Why: weekends on the water.
```

"Measure the garage for shelving" is the subgoal's own task, outside the "Garage cleanup" endeavor.

### Endeavor content: one directory per endeavor

A directory or repo on the ruler's machine, or under `/workspace` on the Grok Bot computer, holding the endeavor's work product, its reference material, and its `courier.md`.

- **Endeavor heading:** a noun-phrase heading directly under the goal or subgoal it serves, with `:endeavor: <computer>:<directory>` in its drawer pointing at its content. The headings and checkboxes below it are the endeavor's tasks. A sub-endeavor is an endeavor heading directly under another one.
- **courier.md:** `<directory>/courier.md`, the endeavor's other people, one entry each in the shape of [assets/courier.md](assets/courier.md); workers live in `<root>/courier.md`. Vizier creates it empty with the endeavor; Courier adds entries, creating the file when missing.

## Processes

### Capture
Append one section to `captures.md` in the shape of [assets/captures.md](assets/captures.md); no body -> title only. Done when the section is the last heading in the file.

### Clarify (Scribe)
Work `captures.md` oldest first. Organize a section when all of these are plain from the item and the kingdom's content:

- It is actionable, takes more than two minutes, and its next action can be written verb-first, physical and visible.
- It serves a goal, dream, or endeavor that already exists in a named domain.
- Its worker is the ruler or a tag in `<root>/courier.md`.
- Its date or `@` context is plain.

A duplicate of an existing task or section: delete it. Leave every other section as written for Vizier. Done when every section is organized, deleted as a duplicate, or left for Vizier.

### Clarify (Vizier)
Work `captures.md` with the ruler one section at a time, oldest first, and Organize each section as soon as it is clarified:

1. **Actionable?** Decide whether a physical, visible action moves it forward. Not actionable: trash it (delete the section), or make it reference for the endeavor it bears on or a dream in a named domain; then go to the next section.
2. **Next action.** Write it verb-first, physical and visible ("Call Dana about the roof quote", not "Roof"), so someone could start it without asking a question.
3. **Two minutes.** Under two minutes: the ruler does it now; delete the section and go to the next.
4. **Who.** Someone else is the best person: name that worker by their tag in `<root>/courier.md`, adding their entry with the ruler when they are new; the task is delegated and counts as waiting-for. Otherwise the ruler keeps it.
5. **Where.** Name the benefit it serves and its domain. Needs more than one action: it is a project, with this next action as its first task; a project producing persistent files is an endeavor.
6. **When.** A hard deadline or a fixed day: name the date. Otherwise name its `@` context (`@home`, `@errands`, …).

Done when `captures.md` holds no sections, or the ruler stops.

### Organize
Write one clarified section where it belongs, as Content shows, then delete the section:

- **Dream:** a benefit with `intent` `maybe` in its domain's `.org`.
- **Reference:** a file in the directory of the endeavor it bears on. No endeavor fits: Vizier runs New endeavor first.
- **Task:** a heading under the benefit it serves, in its domain's `.org`; a project is a heading with its tasks below it.
- **Delegate:** add the worker's tag. **Context:** add the `@` tag. **Date:** `DEADLINE: <YYYY-MM-DD Day>` for a hard deadline or `SCHEDULED: <YYYY-MM-DD Day>` for a fixed day, on the line below the heading.
- **Endeavor:** run New endeavor, then write its tasks under the endeavor heading.

Turn approved strategies into tasks with the strategy-to-actions skill. Done when the item reads back where it belongs and its section is gone from `captures.md`.

### Reflect
For each domain, read `vision.txt` and `osgm.md`, and list its goals, dreams, and open tasks with [references/querying.md](references/querying.md). Done when every domain shows its vision, goals, dreams, and open tasks.

### Strategy
Write the approved vision to `vision.txt`, and the approved benefits, dreams, and goals to `<domain name>.org`. Then rewrite `osgm.md` in the shape of [assets/osgm.md](assets/osgm.md), creating it from the template when missing: Objectives and Goals copied from the `.org`, its Strategies and Measures carried over, and the strategies and measures the ruler approved written in. Done when `osgm.md` reads back with Objectives and Goals matching the `.org`.

### Setup
Follow [setup.md](setup.md). Done when its Report is delivered.

### New region
Create its folder under its kingdom or parent region, then its `vision.txt` and `<domain name>.org` as setup.md's Domain files step does. Done when the folder lists both files.

### New endeavor
Write an endeavor heading directly under the goal or subgoal it serves, as Endeavor content shows. Create its directory when missing, then an empty `courier.md` in it when missing. Done when the heading reads back and the directory lists `courier.md`.
