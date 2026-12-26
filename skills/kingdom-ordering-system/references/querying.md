# Querying a kingdom

A directory argument searches every `*.org` file under it. Read only what the query prints. Put `--headings-only` before the file or directory to print only each match's heading line instead of its subtree, so a match nested under another match is not printed twice.

A worker tag is `#<worker>`: `#` plus the worker's `WORKERS.md` heading. The ruler's tag `#<ruler>` is `#` plus the ruler's name with only letters, digits, and underscores, like `#jesse_nieboer`.

```sh
# benefits
scripts/query.sh <kingdom> '(not (tags "event" "reference"))'                  # benefits
scripts/query.sh <kingdom> '(and (not (todo)) (not (done)) (not (tags "event" "reference")))'   # benefits that aren't next actions
scripts/query.sh <kingdom> '(and (not (todo)) (not (done)) (not (tags "event" "reference")) (not (property "dependencies")))'   # benefits that aren't next actions, for prioritize (blocked ones excluded); or scripts/prioritize-summary.sh <kingdom>
scripts/query.sh <benefits file> '(and (not (todo)) (not (done)) (not (tags "event" "reference")) (not (priority "C")) (not (ancestors (priority "C"))))'   # non-[#C] benefits that aren't next actions, outside [#C] subtrees, for break-down-benefits; or scripts/review-benefits.sh <benefits file>
scripts/query.sh <kingdom> '(and (not (todo)) (not (done)) (not (tags "event" "reference")) (deadline :to 14))'   # benefits that aren't next actions with a deadline within the next 2 weeks, overdue included
scripts/query.sh <kingdom> '(priority "A" "B")'                                # benefits with [#A] or [#B]
scripts/query.sh <kingdom> '(property "dependencies")'                         # benefits that depend on other benefits
scripts/query.sh <kingdom> '(and (not (todo)) (descendants (todo)))'           # projects, and any benefit with at least one next action under it: count each one's next actions

# next actions
scripts/query.sh <kingdom> '(todo "TODO")'                                     # open next actions
scripts/query.sh <kingdom> '(and (todo "TODO") (not (property "dependencies")))'      # open next actions with no dependencies
scripts/query.sh <kingdom> '(and (todo) (or (priority "A" "B") (and (not (priority)) (ancestors (priority "A" "B")))))'  # open next actions with [#A] or [#B], their own or an ancestor's
scripts/query.sh <kingdom> '(and (todo "TODO") (or (not (tags-regexp "^#")) (tags "#<ruler>")))'   # open next actions with no worker tag, or only the ruler's
scripts/query.sh <kingdom> '(and (todo "TODO") (not (tags-regexp "^#")))'                  # open next actions with no worker tag at all, not even the ruler's

# tags
scripts/query.sh <kingdom> '(tags "#dana_smith")'                              # work delegated to one worker, done or not
scripts/query.sh <kingdom> '(tags "event")'                                    # events
scripts/query.sh <kingdom> '(tags "reference")'                                # references

# structure
scripts/query.sh <benefits file> '(level >= 1)'                                # every heading and subheading
scripts/outline.sh <benefits file>                                             # shallow outline: level 1-2 headings only (--max-level N, --match REGEXP)
scripts/query.sh <kingdom> '(property "endeavor")'                             # endeavors
scripts/query.sh <kingdom> '(and (priority "A" "B") (not (done)) (not (todo)) (not (tags "event" "reference")) (not (property "endeavor")) (not (ancestors (property "endeavor"))))'   # open A/B benefits with no endeavor on them or above
scripts/query.sh <kingdom>/<region>/<region>.org '(heading "Exact title")'     # one heading's subtree
```

Folders and charters are not org content, so list them with `find <kos-root> -mindepth 1 -type d -not -path '<kos-root>/inbox*'` and `find <kos-root> -name charter.txt`. Read a `charter.txt` whole; it is short free-form text.

## Delegated next actions

Open delegated next actions are headings without `DONE` that carry a worker tag other than the ruler's. Query each kingdom, not the kos-root.

```sh
scripts/query.sh <kingdom> '(and (not (done)) (tags-regexp "^#") (not (tags "#<ruler>")))'
```
