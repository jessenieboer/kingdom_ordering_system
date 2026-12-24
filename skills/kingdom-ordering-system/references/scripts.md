# Other scripts

Run every script from the kingdom-ordering-system skill folder. `scripts/lib/` holds helpers the scripts load; keep it beside them whenever `scripts/` is copied or installed.

- `captures.sh list <capture-file> [--from <N>] [--limit <M>] [--preview-chars <K>]`: list top-level captures as a compact, numbered table (`INDEX LINE TITLE SOURCE PREVIEW [DUPLICATE]`).
- `captures.sh append <capture-file> <heading> <source> [--body <text> | --body-file <path>]`, or `captures.sh append <capture-file> --batch <jsonl-file>`: add one capture, or a batch, to the capture file (`-` reads JSONL from stdin; each line has `heading`, `source`, and optional `body`). Each capture is a top-level heading with `:SOURCE:`. The script escapes body lines Org would read as headings, checks the result with Emacs, and leaves the capture file unchanged if a check fails.
- `captures.sh apply <capture-file> <plan-jsonl-file> [--dry-run]`: apply a JSONL batch of capture actions (`archive`, `refile`, `inline_note`, `skip`) in one all-or-nothing Emacs-checked pass (`-` reads JSONL from stdin). Each line names one capture by 1-based `index` (from `captures.sh list`) and/or `line`, plus optional `title` assertion, `action`, and action fields (`target_file`, `target_heading`, `new_title`, `tags`, `keep_priority`, `date`, `note`). On `refile` with `new_title`, preserves `COMMENT` keywords and rejects titles already present in `target_file`.
- `clean-dependencies.sh <kos-root> <top-level>`: archive `DONE` headings under `<top-level>`, drop `DONE`/archived dependency IDs, promote open `TODO` dependencies to `[#A]`, strip `#<worker>` tags from open headings that still have `:dependencies:` (one `untagged` line per tag removed), report unresolved or duplicate IDs, and list remaining open `TODO`s.
- `create-kos-root.sh <kos-root>`: create a kos-root with `inbox/`, `charter.txt`, and `inbox/captures.org`.
- `domain.sh show <kos-root>`: show the domain hierarchy.
- `domain.sh create <kos-root> <domain>`: create a domain folder with its new-domain files.
- `domain.sh move <kos-root> <domain> <new-parent>`: move a domain folder under a new parent (`.` for the kos-root itself).
- `domain.sh rename <kos-root> <domain> <new-name>`: rename a domain folder and its benefits and archive files.
- `domain.sh retire <kos-root> <domain>`: move a domain folder into `<kos-root>-retired`.
- `domain.sh append-archive <kos-root> <from-domain> <to-domain>`: append one domain's archive file to another's.
- `domain.sh merge-workers <src-workers> <dst-workers>`: merge one WORKERS.md's entries into another.
- `install-kos-sync.sh <kos-root>`: install `kos-sync` and start the background sync.
- `install-org-ql.sh`: install Emacs and org-ql, which Query needs.
- `kos-sync once [kos-root] | ensure [kos-root] | stop | status`: sync the kos-root with its origin; `status` shows whether it runs.
- `librarian-lines.sh <directory>`: print every unique line of every LIBRARIAN.md under a directory.
- `merge-agents.sh <directory>`: merge every AGENTS.md under a directory into one text.
