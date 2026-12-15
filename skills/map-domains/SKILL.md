---
name: map-domains
description: Shows the domain hierarchy, then creates, moves, renames, merges, splits, or retires domains after the ruler confirms each change. Use when asked to create or change domains.
---

# map-domains

1. Show the ruler the current hierarchy: every kingdom and region folder under the kos-root, nested as they are, skipping `inbox/`.
2. Iterate on the changes the ruler wants, skipping what the ruler already gave:
   - the operation and the domains it touches
   - the name and place of each domain it creates
   - the destination of each benefit, `WORKERS.md` entry, region, and archive file a domain gives up: propose one for every item, asking only where you can't tell
   Each round, present the ruler with the resulting hierarchy. Touch no files before confirmation. Done when the ruler confirms they're satisfied with the change list.
3. Apply each confirmed change as its operation below.
4. Report what changed: each domain created, moved, renamed, merged, split, or retired, with its place in the hierarchy.

## Operations
- **Create:** `mkdir -p` each folder under its parent: a kingdom under the kos-root, a region under its kingdom or region. In each new folder add these files only if they don't already exist: an empty `charter.txt`, and `<domain name>.org` named after the folder, with `#+ARCHIVE: %s_archive::` as its first line and `#+STARTUP: logdone` as its second; in a kingdom folder also add `WORKERS.md` the same way.
- **Move:** `mv` the folder under its new parent. A kingdom that becomes a region has its `WORKERS.md` merged into its new parent kingdom's, then removed. A region that becomes a kingdom gets a `WORKERS.md`, added as in Create.
- **Rename:** `mv` the folder to its new name, and rename its `<domain name>.org` and `<domain name>.org_archive` to match.
- **Merge:** Create the merged domain unless it is one of the old ones. Empty each old domain that isn't the merged domain into it, append each old archive file to the merged domain's archive file, and merge their `WORKERS.md` entries, then retire the old folders other than the merged domain's.
- **Split:** Create each new domain. Empty the old domain into them as confirmed, put its archive file where confirmed, then retire its folder unless it is one of the new domains.
- **Retire:** Empty the domain as confirmed, move each of its regions where confirmed, then retire its folder.

To empty a domain, Query its benefits file `'(level 1)'` and move each heading: Refile it at top level to its destination domain's benefits file, or Archive it when the ruler says so. To retire a folder, `mkdir -p "/workspace/<kos-root>-retired"`, then move the folder into it.
