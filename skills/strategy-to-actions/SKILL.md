---
name: strategy-to-actions
description: Turns the strategy of active domains into clarified next actions with the ruler, and files them under their goals and endeavors. Use when Vizier plans how to reach a goal, or when Strategist messages the domains whose strategy or priorities changed.
---

# strategy-to-actions

## Ground
- Next action: a task, one action aimed at at least one goal. A verb phrase that starts with a physical, visible verb (call, email, draft, buy), doable in one sitting, with a done state anyone could check.

## Inputs
- The domains Strategist listed, or the domain or goal the ruler named; otherwise every active domain.

## Workflow
1. Load kingdom-ordering-system. Read each kingdom's `strategy.md` for its `Active:` line, then read, for each active domain, its strategy and measures, the goals it serves (with their parent goals and subgoals, priorities, and `dependencies`), and their existing endeavors and tasks. The strategy and the goals disagree -> trust the goals and tell the ruler the strategy needs updating with Strategist. Done when you can list them.
2. List the goals that lack enough next actions: no endeavor and no open task, or a strategy that calls for an action no task covers. Order them with `[#A]` first, each after the goals it depends on.
3. For each goal in that order, shape the work with the ruler. Each action the strategy calls for becomes a task, or, when it takes more than a plain list, an endeavor under its goal or under a new subgoal of it (a new goal gets `[#C]`, as kingdom-ordering-system shows for goal); a sub-endeavor sits under another endeavor. Measures stay in the strategy. Goal with no strategy -> ask the ruler how they mean to reach it, then shape from the answer. Done when the ruler approves the shape and every endeavor names its goals, or when the ruler stops.
4. Write next actions: at least one for every endeavor, and for every goal with no endeavor. Rewrite each vague item ("work on SEO", "plan the move") until it meets the Ground definition. Done when every endeavor has a next action and every task meets the definition.
5. Write each new endeavor as a heading under its goal in the benefits file, then run New endeavor in your description for it. Write each task as a `TODO` child heading under its goal or endeavor heading; a task already elsewhere -> Refile it there. Done when every endeavor heading is written, every New endeavor run is done, and every task is written.
6. A task clearly needs a date -> ask the ruler for it, and any time, repeater, or warning, then Set a date on it. Leave every other task undated.
7. New tasks written -> message Tactician the domains that have them, so it can run Task Tactics. Done when sent, or when no new tasks were written.
8. Report: endeavors and next actions, grouped by goal.
