# Querying a kingdom

Query with `scripts/query.sh <file-or-dir> '<org-ql query>'`, run from this skill's folder. It searches a file, or every `*.org` file under a directory, and prints each match's file, outline path, and subtree, so read only what it prints. The inbox is not kingdom content until refiled, so query a kingdom or region folder, not the kos-root.

```sh
# benefits
scripts/query.sh <kingdom> '(not (tags "event" "reference"))'                  # benefits
scripts/query.sh <kingdom> '(priority "A" "B")'                                # benefits with [#A] or [#B]
scripts/query.sh <kingdom> '(property "dependencies")'                         # benefits that depend on other benefits
scripts/query.sh <kingdom> '(and (not (todo)) (descendants (todo)))'           # projects, and any benefit with at least one next action under it: count each one's next actions

# next actions
scripts/query.sh <kingdom> '(todo "TODO")'                                     # open next actions
scripts/query.sh <kingdom> '(and (todo) (or (priority "A" "B") (and (not (priority)) (ancestors (priority "A" "B")))))'  # open next actions with [#A] or [#B], their own or an ancestor's

# tags
scripts/query.sh <kingdom> '(tags "#dana_smith")'                              # work delegated to one worker, done or not
scripts/query.sh <kingdom> '(tags "event")'                                    # events
scripts/query.sh <kingdom> '(tags "reference")'                                # references

# structure
scripts/query.sh <benefits file> '(level >= 1)'                                # every heading and subheading
scripts/query.sh <kingdom> '(property "endeavor")'                             # endeavors
scripts/query.sh <kingdom>/<region>/<region>.org '(heading "Exact title")'     # one heading's subtree
```

Folders and charters are not org content, so list them with `find <kos-root> -mindepth 1 -type d -not -path '<kos-root>/inbox*'` and `find <kos-root> -name charter.txt`. Read a `charter.txt` whole; it is short free-form text.

## Contexts

Physical context, and when to leave a tag off:

- Can do anywhere, includes talking to Grok Bot -> no tag.
- Lots of text editing, computer only -> `@computer`.
- A call, text, or phone app -> `@phone`.
- Out of the house -> `@out_and_about`.

Energy context, and when to leave a tag off:

- Any energy level -> no tag.
- Creative work, problem solving, writing, programming -> `@high-energy`
- Routine work, chores, non-creative computer work  -> `@medium-energy`
- Simple work, quick and easy tasks, listening and watching -> `@low-energy`
- None fits -> no tag.

```sh
scripts/query.sh <kingdom> '(tags "@out_and_about")'                           # one physical context
scripts/query.sh <kingdom> '(tags "@high-energy")'                             # one energy context
scripts/query.sh <kingdom> '(tags "@computer" "@phone" "@out_and_about")'      # every heading with a physical context
scripts/query.sh <kingdom> '(tags "@high-energy" "@medium-energy" "@low-energy")'  # every heading with an energy context
```

## Delegated next actions

Open delegated next actions are headings without `DONE` that carry a worker tag, a `#` tag rather than `@`, excluding the ruler's tag. Query each kingdom, not the kos-root. The worker's entry is in the kingdom's `courier.md`.

```sh
scripts/query.sh <kingdom> '(and (not (done)) (tags-regexp "^#") (not (tags "#<ruler>")))'
```
