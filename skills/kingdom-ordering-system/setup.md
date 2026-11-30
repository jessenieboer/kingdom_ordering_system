# Setup

Lays out the ruler's kingdoms as folders of org files under `/workspace/<root>` on the Grok Bot computer. What each folder and file means: Content in [SKILL.md](SKILL.md).

## Inputs
- Root folder name, from the ruler.
- Hierarchy (optional): kingdoms, each with its regions; regions can nest. A one-line vision per domain when the ruler has one.
- Workers (optional): the people, groups, and bots the ruler delegates to, each with their channel and how they want tasks sent.

## Steps
1. **Root.** `mkdir -p "/workspace/<root>"`. Done when the root exists and its name is in your memory.
2. **Folders.** Under the root: one folder per kingdom, its region folders inside it, and one `inbox` folder beside the kingdoms, each made with `mkdir -p` so existing folders stay. No hierarchy -> only `inbox`. Done when a listing shows every folder.
3. **Domain files.** In every kingdom and region folder, add `vision.txt` (the ruler's vision line, or empty) and `<domain name>.org` (empty), named after the folder; keep any file already there. Leave `inbox` empty: the first capture creates `captures.md`. Benefits, goals, and `osgm.md` come later, from Strategist. Done when every domain folder lists both files.
4. **Workers.** Settle each worker's tag with the ruler, in the form Workers in [SKILL.md](SKILL.md) gives, and add one entry per worker to `<root>/courier.md` in the shape of [assets/courier.md](assets/courier.md); keep entries already there. No workers -> leave it unwritten. Done when `courier.md` reads back with every worker, or there are none.
5. **Report:** the root's path, the folders and files created or found, the KOS Inbox (`inbox/captures.md`), and the worker tags.
