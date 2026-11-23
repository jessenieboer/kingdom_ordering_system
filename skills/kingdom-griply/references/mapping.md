# Kingdom → Griply mapping

From the concepts table (`griply impl` and `griply notes` columns) and the `* griply` notes in `writing/kingdom_gtd.org`, which is the source of truth; the tools are the `user-griply` connector's. A blank Griply cell is blank in the table.

| kingdom concept | griply impl            | griply notes        | read with                                     | write with                                          |
|-----------------+------------------------+---------------------+-----------------------------------------------+-----------------------------------------------------|
| authority       |                        |                     |                                               |                                                     |
| benefit         | goal                   |                     | `get_hierarchy`, `get_goal`                   | `create_goal`, `update_item`                        |
| context         | tags beginning with @  |                     | `search_tasks` with `tagName`                 | `create_tags`; `create_tasks` `tagIds`, `update_tasks` `addTagIds` |
| domain          | life area              |                     | `get_hierarchy` (`lifeAreaId`)                | `create_life_area`, `update_item`                   |
| dream           | goal with no impact    |                     | as benefit                                    | `create_goal` without `impact`                      |
| goal            | goal with impact       |                     | as benefit                                    | `create_goal` with `impact` high/medium/low         |
| inbox           | inbox                  |                     | `search_tasks` with `inbox: true`             | `create_tasks` with no links, day, or deadline      |
| kingdom         | set of life areas      |                     | `get_hierarchy`                               | —                                                   |
| project         | project                | orthogonal to goal? | `get_goal`, `get_hierarchy` (`goalId`)        | `create_project`                                    |
| region          | life area              |                     | `get_hierarchy` (`lifeAreaId`)                | `create_life_area`, `update_item`                   |
| ruler           | account owner          |                     | `get_profile`                                 | —                                                   |
| task            | 'task'                 |                     | `search_tasks`, `get_tasks`                   | `create_tasks`, `update_tasks`, `complete_tasks`    |
| worker          |                        |                     |                                               |                                                     |
| vision          | vision in life area    |                     | `get_hierarchy` with `lifeAreaId` (full text) | `update_item` `appendToVision` / `replaceVision`    |

Notes in the file, verbatim:

- griply: use project when local content exists
- in list = griply inbox
- someday/maybe list = Someday/Maybe goal
- delegation = tags?
- habits: clear inbox daily
