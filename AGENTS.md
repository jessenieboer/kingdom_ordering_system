# kingdom_ordering_system

Skills and Grok Bot definitions that map kingdom concepts to implementations. Jesse is the ruler; his kos-root is `/workspace/jessenieboer` on the Grok Bot computer. Jesse imports only Bootstrapper as a bot template, which in turn sets up every onther bot besides Journeymen.

## Editing

- File open in Jesse's Emacs (`(find-buffer-visiting "<abs path>")` is non-nil via `emacsclient --eval`) -> edit and save it through `emacsclient`, once `(buffer-modified-p …)` is nil and `(verify-visited-file-modtime buf)` is true; modified or stale -> stop and ask Jesse. Prefer targeted block edits (`replace-org-block.sh`) over whole-file replacement.
- edit files in place; do not back up
- Edit the org source, never a tangled output (`bots/*.json`). In `bots/grok_bots.org`, named blocks that expand `<<refs>>` need `:noweb yes`; bot blocks carry a `:json` header
- per-bot skills live in `bots/grok_bots.org`, not skills/
- do not retangle

## Git

- Commit only when Jesse asks, with the git-commit skill. Do not stage untracked files you didn't touch. Never stash, reset, or check out; leave uncommitted work in place.
- The `jn` branch is public: the stock list sources skills from skill folder URLs.

## Environment

- The nixos host has no `python3`; use `rg`, `sed`, or `awk`.
- `shellcheck` is not on `PATH` on `nixos`; lint script copies on the Grok Bot computer instead.

## Staging

- Stage files transferred from the Grok Bot computer to `nixos` in `.devenv/kos-staging/` in this repo, which `.gitignore` already ignores (`.devenv*`). Transfers there succeed reliably, unlike `/tmp`. Delete the staged files after syncing them into place.

## Tools

- Combine independent read-only lookups (`rg`, `git`, file reads) into one shell command.
- Read `bots/grok_bots.org` by whole bot or skill block, with line numbers from `grep -n '^\*+ ' bots/grok_bots.org`.
- Put `awk` or shell with `$` or backticks in a script file, or in a heredoc with a quoted delimiter such as `<<'PY'`, run with bash.

## Layout

- `attic/` holds unused legacy skills, untracked, outside `skills/` and the stock list.
