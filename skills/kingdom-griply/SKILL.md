---
name: kingdom-griply
description: Run a kingdom in Griply. Use when setting up a new kingdom in Griply, or adding, updating, completing, finding, or querying its life areas, visions, goals, dreams, projects, tasks, contexts, or inbox through the Griply connector.
---

# kingdom-griply (preliminary)

Kingdoms live in Griply through the MCP namespace `user-griply`. The connector needs Griply Premium; without it every call answers "MCP is part of Griply Premium". Each tool's own description carries its rules (preview before writes, `get_hierarchy` before creating); follow them. Anything the source leaves open is a TODO; leave it open rather than settling it yourself. The same concepts in the repo are `kingdom-git-operation` and `kingdom-org-operation`.

- **New kingdom, or a first-time setup step** (life areas, visions, context tags, starting habits): follow [references/setup.md](references/setup.md).
- **Which Griply item and tool a concept uses**: [references/mapping.md](references/mapping.md).
- **What a kingdom term means**: [references/concepts.md](references/concepts.md).

## Daily operation

Read the tree once, then narrow by id; ask for details only for the ids you need.

1. `get_hierarchy` with no arguments: every life area (with the first 250 characters of its vision), top-level goals, open projects, habits, and tags, with ids. Follow `nextCursor` if present.
2. `get_hierarchy` with `lifeAreaId` or `goalId`: one domain or one benefit and everything under it. Use this instead of `get_goal` per item.
3. `search_tasks` with `lifeAreaId`, `goalId`, `projectId`, `tagName` (an `@` context), `inbox`, or `query`: a life area filter covers every goal under it, so one search per life area replaces one per goal. It returns names, dates, and links only.
4. `get_tasks` with up to 25 ids in one call for descriptions, schedules, and subtasks.

A dream is a goal with no `impact`. Committing to one is `update_item` setting `impact`; `impact: null` turns a goal back into a dream. Several writes at once go through `preview_plan`, shown to the user, then `apply_plan`.

- TODO: confirm `get_hierarchy` reports `impact` per goal (unverified: the connector needs Griply Premium).
- TODO: project. The table defines a kingdom project as the actual work outside the kingdom aimed at a kingdom goal, which fits a Griply project under that goal (`parentGoalIds`); the griply notes still ask "orthogonal to goal?" and say "use project when local content exists". Confirm both, and what local content means.
- TODO: worker. The Griply column is blank; the notes ask "delegation = tags?" (`tagIds`).
- TODO: authority and worker permissions (blank in the table; Griply shared tags are the only sharing the connector shows).
