# Querying a kingdom

Query with `scripts/query.sh <file-or-dir> '<org-ql query>'`, run from this skill's folder. It searches a file, or every `*.org` file under a directory, and prints each match's file, outline path, and subtree, so read only what it prints. The inbox is not kingdom content until refiled, so query a kingdom or region folder, not the kos-root.

```sh
# benefits by intent
scripts/query.sh <kingdom> '(property "intent" "yes")'                         # goals and subgoals
scripts/query.sh <kingdom> '(property "intent" "maybe")'                       # dreams

# tags
scripts/query.sh <kingdom> '(tags "#dana_smith")'                              # work delegated to one worker, done or not
scripts/query.sh <kingdom> '(tags "@out_and_about")'                           # tasks in one context
scripts/query.sh <kingdom> '(tags "@computer" "@phone" "@out_and_about")'      # every heading with a context

# structure
scripts/query.sh <kingdom> '(property "endeavor")'                             # endeavors
scripts/query.sh <kingdom>/<region>/<region>.org '(heading "Exact title")'     # one heading's subtree
```

Folders and visions are not org content, so list them with `find <kos-root> -mindepth 1 -type d -not -path '<kos-root>/inbox*'` and `find <kos-root> -name vision.txt`. Read a `vision.txt` whole; it is short free-form text.

## Delegated tasks

Open delegated tasks are headings without `DONE` that carry a worker tag, a `#` tag rather than `@`:

```sh
scripts/query.sh <kos-root> '(and (not (done)) (tags-regexp "^#"))'
```

The worker's entry is in the kingdom's `courier.md`.
