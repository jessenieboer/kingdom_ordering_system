---
name: install-kos-sync
description: Installs and starts the background git sync that keeps the kos-root matched to its git remote on the Grok Bot computer. Use during setup, or when `kos-sync status` shows it stopped.
---

# install-kos-sync

Done when the status check shows the sync running, or you have told the ruler the install failed.

Every 60 seconds the sync commits kos-root changes as `kos: sync`, rebases onto origin, and pushes. It idles until the kos-root is a git repo with an `origin` remote. A rebase conflict is aborted, leaving local work in place, and logged as `CONFLICT` in `~/.local/state/kos-sync/sync.log`.

1. Install the script: `install -D -m 755 <this skill's folder>/scripts/kos-sync.sh ~/.local/bin/kos-sync` ([scripts/kos-sync.sh](scripts/kos-sync.sh)).
2. Start it on the kos-root, restarting any older copy: `kos-sync stop; kos-sync ensure /workspace/<kos-root>`.
3. Status check: `kos-sync status` prints `running`.
