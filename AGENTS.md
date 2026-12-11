# kingdom_ordering_system

Skills and Grok Bot definitions that map kingdom concepts to implementations. Jesse is the ruler; his kos-root is `/workspace/jessenieboer` on the Grok Bot computer. Write every agent-facing doc here (skills, bot descriptions, this file) with the writing-for-agents skill.

## Editing

1. Back up every file you touch to `/tmp/<path_with_underscores>.bak-<YYYYMMDD-HHMMSS>`.
2. File open in Jesse's Emacs (`(find-buffer-visiting "<abs path>")` is non-nil via `emacsclient --eval`) -> edit and save it through `emacsclient`, once `(buffer-modified-p …)` is nil; modified -> stop and ask Jesse. Otherwise edit it directly.
3. Edit the org source, never a tangled output (`bots/*.json`, or a `skills/*/SKILL.md` that `grok_bots.org` tangles). In `bots/grok_bots.org`, named blocks that expand `<<refs>>` need `:noweb yes`; bot blocks carry a `:json` header; skill blocks tangle to `../skills/<name>/SKILL.md` with `:noweb yes :mkdirp yes`.
4. After editing `grok_bots.org`, re-tangle with `emacsclient --eval '(let ((org-confirm-babel-evaluate nil)) (org-babel-tangle-file "<abs path>"))'`, then diff each output against its backup. Report any change you didn't make, since Jesse's own edits ride along; don't revert it.
5. Renaming -> `rg` the repo for the old name and update every hit, including `grok_bots.org`'s stock list.

## Going live

Once Jesse has asked for or approved an edit:
1. Changed skill -> Librarian reinstalls it from its nixos repo copy; deleting one -> Librarian, after Jesse confirms the names. Wait for Librarian's confirmation.
2. Set each changed bot description live from its text in `bots/kos-bootstrapper.json`: UpdateAgent, or UpdateProfile for your own.
3. A routine that names a renamed skill -> ask its bot to repoint it.

## Git

- Commit only when Jesse asks, with the git-commit skill, and only what is already staged. Never stash, reset, or check out; leave uncommitted work in place.
- Push and create bots only when Jesse asks.
- The `jn` branch is public: the stock list sources skills from raw `SKILL.md` URLs.

## Environment

- The nixos host has no `python3`; use `rg`, `sed`, or `awk`.

## Layout

- Bot jobs, routing, and terms are in `skills/kingdom-ordering-system/SKILL.md`. Each bot's description, in `bots/grok_bots.org`, names the skills it runs.
- Jesse imports only Bootstrapper as a bot template, so every bot's first-run setup belongs in Bootstrapper's workflow, and a Journeyman's in hire-journeyman, never in a separate getting-started skill.
- A SKILL.md `name` wins over its LIBRARIAN.md entry name.
- The glossary belongs to kingdom-ordering-system. Regenerate `GLOSSARY.md` from `.toolboxes/glossary_toolbox/glossary.org`.
- `attic/` holds unused legacy skills, untracked, outside `skills/` and the stock list.
