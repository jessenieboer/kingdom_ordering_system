---
name: kingdom-griply
description: Run a kingdom in Griply. Use when setting up a new kingdom in Griply, or adding, updating, completing, finding, or querying its life areas, visions, goals, dreams, projects, tasks, contexts, or inbox through the Griply connector.
---

## Connecting to Griply

Kingdoms live in Griply through the MCP namespace `user-griply`.
The connector needs Griply Premium; without it every call answers "MCP is part of Griply Premium". Each tool's own description carries its rules (preview before writes, `get_hierarchy` before creating); follow them. 


## Mapping kingdom concepts to Griply
| kingdom concept | griply                                     |
|-----------------+--------------------------------------------------------------|
| benefit         | goal                                                         |
| context         | tag beginning with #                                         |
| domain          | any life area                                                |
| dream           | goal with no impact                                          |
| goal            | goal with impact                                             |
| inbox           | inbox                                                        |
| kingdom         | a life area plus all other life areas prefixed with its name |
| project         | project                                                      |
| region          | life area with kingdom name as a prefix                      |
| ruler           | account owner                                                |
| task            | task                                                         |
| worker          | tag beginning with @                                         |
| vision          | vision in life area                                          |

- need fuller meaning of a term -> `kingdom-ordering-system`
Jesse Nieboer
