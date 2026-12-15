# Querying a kingdom

A directory argument searches every `*.org` file under it. Read only what the query prints.

A worker tag is `#<worker>`: `#` plus the worker's `WORKERS.md` heading. The ruler's tag `#<ruler>` is `#` plus the ruler's name with only letters, digits, and underscores, like `#jesse_nieboer`.

```sh
# benefits
scripts/query.sh <kingdom> '(not (tags "event" "reference"))'                  # benefits
scripts/query.sh <kingdom> '(priority "A" "B")'                                # benefits with [#A] or [#B]
scripts/query.sh <kingdom> '(property "dependencies")'                         # benefits that depend on other benefits
scripts/query.sh <kingdom> '(and (not (todo)) (descendants (todo)))'           # projects, and any benefit with at least one next action under it: count each one's next actions

# next actions
scripts/query.sh <kingdom> '(todo "TODO")'                                     # open next actions
scripts/query.sh <kingdom> '(and (todo) (or (priority "A" "B") (and (not (priority)) (ancestors (priority "A" "B")))))'  # open next actions with [#A] or [#B], their own or an ancestor's
scripts/query.sh <kingdom> '(and (todo "TODO") (or (not (tags-regexp "^#")) (tags "#<ruler>")))'   # open next actions with no worker tag, or only the ruler's
scripts/query.sh <kingdom> '(and (todo "TODO") (not (tags-regexp "^#")))'                  # open next actions with no worker tag at all, not even the ruler's

# tags
scripts/query.sh <kingdom> '(tags "#dana_smith")'                              # work delegated to one worker, done or not
scripts/query.sh <kingdom> '(tags "event")'                                    # events
scripts/query.sh <kingdom> '(tags "reference")'                                # references

# structure
scripts/query.sh <benefits file> '(level >= 1)'                                # every heading and subheading
scripts/query.sh <kingdom> '(property "endeavor")'                             # endeavors
scripts/query.sh <kingdom> '(and (priority "A" "B") (not (done)) (not (todo)) (not (tags "event" "reference")) (not (property "endeavor")) (not (ancestors (property "endeavor"))))'   # open A/B benefits with no endeavor on them or above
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

- Creative work, problem solving, writing, programming -> `@high_energy`
- Routine work, chores, non-creative computer work  -> `@medium_energy`
- Simple work, quick and easy tasks, listening and watching -> `@low_energy`
- Any energy level, or none fits -> no tag.

```sh
scripts/query.sh <kingdom> '(tags "@out_and_about")'                           # one physical context
scripts/query.sh <kingdom> '(tags "@high_energy")'                             # one energy context
scripts/query.sh <kingdom> '(tags "@computer" "@phone" "@out_and_about")'      # every heading with a physical context
scripts/query.sh <kingdom> '(tags "@high_energy" "@medium_energy" "@low_energy")'  # every heading with an energy context
```

## Delegated next actions

Open delegated next actions are headings without `DONE` that carry a worker tag other than the ruler's. Query each kingdom, not the kos-root.

```sh
scripts/query.sh <kingdom> '(and (not (done)) (tags-regexp "^#") (not (tags "#<ruler>")))'
```
