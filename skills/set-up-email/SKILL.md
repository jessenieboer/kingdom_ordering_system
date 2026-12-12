---
name: set-up-email
description: Sets up one email address to mirror the domain hierarchy as folders, keeps them in sync, and creates platform rules that route mail to a domain folder or trash noise. Use when adding a managed address, when domains change, or when the ruler approves a rule.
---

# set-up-email

Mirror the domain hierarchy in one mailbox, so each domain's mail has a folder. Prefer folders; use the platform's closest equivalent where it has none ([Providers](#providers)). Remove a folder or create a rule only after the ruler approves.

## Set up and sync
1. List the mailbox's folders and the domains: every kingdom and region folder under the kos-root, skipping `inbox/`. Done when both are listed.
2. Create a folder for each domain without one, nested as the domains are: a region's folder inside its kingdom's or parent region's. Done when every domain has a folder.
3. A domain without a folder beside a folder without a domain looks like a rename -> ask the ruler, and rename the folder on yes. Done when each such pair is renamed or confirmed as unrelated.
4. A folder without a domain -> propose removing it. On approval, move its messages to the inbox, then remove it. Done when each such folder is removed or kept by the ruler.

## Rules
Starts when a recurring sender or pattern is routed to one domain or trashed as noise, and the ruler wants the platform to do it automatically.
1. Show the ruler the sender or pattern, the action (move to a domain's folder, or trash), and where the rule will live. Done when the ruler approves.
2. Create the rule where the platform keeps rules. Done when the platform lists the rule.
3. Remember the rule in memory. Done when memory names the sender or pattern and its action.

## Providers
Add platform notes here as they are learned.

- **Outlook:** connector, or webmail. Folders nest; create each kingdom's folder beside Inbox. Rules live in Settings > Mail > Rules, or through the connector when it exposes message rules.
- **Proton Mail:** webmail, or Proton Mail Bridge over IMAP. Folders nest, up to three levels; use folders, not labels. Bridge shows folders as `Folders/<name>`. Filters live in Settings > Filters in webmail, with Sieve for custom ones; Bridge exposes mail only, so create filters in webmail.
- **Gmail:** connector, or webmail. No folders: a nested label (`Kingdom/Region`) with `INBOX` removed acts as one. Create filters with Settings > Filters and Blocked Addresses, or through the connector when it exposes filters: apply the label and skip the inbox, or delete to trash.
