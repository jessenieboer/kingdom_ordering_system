---
name: find-skills
description: Finds published agent skills that fit a request by searching skills.sh and popular skill repos. Use when the user asks for a skill that does something, or whether one exists.
---

# find-skills

## Inputs
- What the skill should do, from the user or the bot that asked.

## Sources
Search in this order:
1. skills.sh, the largest index. `https://skills.sh/api/search?q=<keywords>` returns JSON `skills`, each with `source` (GitHub owner/repo), `skillId`, and `installs`. One skill's page is `https://skills.sh/<source>/<skillId>`.
2. anthropics/skills: `https://github.com/anthropics/skills/tree/main/skills`
3. openai/skills: `https://github.com/openai/skills/tree/main/skills`, curated ones under `.curated`
4. vercel-labs/agent-skills: `https://github.com/vercel-labs/agent-skills/tree/main/skills`
5. github/awesome-copilot: `https://github.com/github/awesome-copilot/tree/main/skills`
6. VoltAgent/awesome-agent-skills, a curated list linking to more repos: `https://github.com/VoltAgent/awesome-agent-skills`

## Workflow
1. Turn the request into two or three keyword queries.
2. Search the sources in order. Done when you hold three strong candidates or every source is searched.
3. Read each candidate's SKILL.md and keep the ones whose description fits the request. Note each one's raw URL: `https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>/SKILL.md`. Done when every candidate is read.
4. Report up to five candidates, best first, each as a LIBRARIAN.md line `<name>: <raw SKILL.md URL>` followed by why it fits, its source, and its installs when skills.sh gives them. None fit -> say so and list the queries tried.
5. User picks skills -> run stock-library with the picked lines as a pasted list.
