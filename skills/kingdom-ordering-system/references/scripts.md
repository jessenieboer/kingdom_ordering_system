# Other scripts

Run every script from the kingdom-ordering-system skill folder. `scripts/lib/` holds helpers the scripts load; keep it beside them whenever `scripts/` is copied or installed.

- `append-archive.sh <kos-root> <from-domain> <to-domain>`: append one domain's archive file to another's.
- `clean-dependencies.sh <kos-root> <top-level>`: archive `DONE` headings under `<top-level>`, drop `DONE`/archived dependency IDs, promote open `TODO` dependencies to `[#A]`, strip `#<worker>` tags from open headings that still have `:dependencies:` (one `untagged` line per tag removed), report unresolved or duplicate IDs, and list remaining open `TODO`s.
- `create-domain.sh <kos-root> <domain>`: create a domain folder with its new-domain files.
- `create-kos-root.sh <kos-root>`: create a kos-root with `inbox/`, `charter.txt`, and `inbox/captures.org`.
- `install-kos-sync.sh <kos-root>`: install `kos-sync` and start the background sync.
- `install-org-ql.sh`: install Emacs and org-ql, which Query needs.
- `kos-sync once [kos-root] | ensure [kos-root] | stop | status`: sync the kos-root with its origin; `status` shows whether it runs.
- `librarian-lines.sh <directory>`: print every unique line of every LIBRARIAN.md under a directory.
- `merge-agents.sh <directory>`: merge every AGENTS.md under a directory into one text.
- `merge-workers.sh <src-workers> <dst-workers>`: merge one WORKERS.md's entries into another.
- `move-domain.sh <kos-root> <domain> <new-parent>`: move a domain folder under a new parent.
- `rename-domain.sh <kos-root> <domain> <new-name>`: rename a domain folder and its benefits and archive files.
- `retire-domain.sh <kos-root> <domain>`: move a domain folder into `<kos-root>-retired`.
- `show-domains.sh <kos-root>`: show the domain hierarchy.
