# Setting up a kingdom in Griply

First-time steps for a new kingdom, through the `user-griply` connector. Follow the [mapping](mapping.md). Where the source (`writing/kingdom_gtd.org`, whose kingdoms and domains may already be drafted with one-line visions) is silent, the step is a TODO; leave it open rather than settling it yourself.

1. **Read first.** `get_hierarchy` with no arguments, so existing life areas and tags are reused rather than duplicated.
2. **Life areas.** One per domain and region (`create_life_area`), or all at once with their visions, first goals, and habits through `preview_plan` (`lifeAreas`, `visions`, `goals`, `habits`) → `apply_plan`.
   - TODO: kingdom boundary. Griply has no kingdom object; which life areas belong to which kingdom (one account for all of them? a naming convention?).
   - TODO: regions. Life areas are flat, so a region under a domain has no nesting here.
3. **Visions.** Set each life area's vision with `update_item` `replaceVision`, only with text the user has seen.
4. **Context tags.** Create the `@` tags with `create_tags`.
5. **First benefits.** Add starting dreams and goals.
   - TODO: someday/maybe. The notes say "Someday/Maybe goal", one goal holding the list; the table says each dream is a goal with no impact. Pick one.
6. **Habits.** The notes list "clear inbox daily": a habit is `create_tasks` with `repeat` and `showInHabitList: true`.
   - TODO: confirm kingdoms set this habit up, and on which life area.

Done when `get_hierarchy` shows a life area with its vision for every domain, and the `@` tags.
