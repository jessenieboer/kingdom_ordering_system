# kingdom_ordering_system

Skills and Grok Bot definitions that map kingdom concepts to implementations. Jesse is the ruler; his kos-root is `/workspace/jessenieboer` on the Grok Bot computer. Jesse imports only Bootstrapper as a bot template, which in turn sets up every onther bot besides Journeymen.

## Editing

- File open in Jesse's Emacs (`(find-buffer-visiting "<abs path>")` is non-nil via `emacsclient --eval`) -> edit and save it through `emacsclient`, once `(buffer-modified-p …)` is nil; modified -> stop and ask Jesse.
- edit files in place; do not back up
- Edit the org source, never a tangled output (`bots/*.json`). In `bots/grok_bots.org`, named blocks that expand `<<refs>>` need `:noweb yes`; bot blocks carry a `:json` header
- do not retangle

## Git

- Commit only when Jesse asks, with the git-commit skill, and only what is already staged. Never stash, reset, or check out; leave uncommitted work in place.
- The `jn` branch is public: the stock list sources skills from raw `SKILL.md` URLs.

## Environment

- The nixos host has no `python3`; use `rg`, `sed`, or `awk`.

## Layout

- `attic/` holds unused legacy skills, untracked, outside `skills/` and the stock list.
