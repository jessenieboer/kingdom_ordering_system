---
name: manage-endeavors
description: Recommends endeavors for `[#A]` and `[#B]` benefits, sets one up with its Journeyman, or retires one. Use when recommending, starting, or retiring an endeavor.
---

# manage-endeavors

## Recommend
1. Query each domain for open benefits that are not next actions, with `[#A]` or `[#B]` and no `endeavor` property on themselves or any ancestor, as kingdom-ordering-system's references/querying.md shows. Done when you hold the list.
2. For each, would the work need or produce lasting files on disk, such as a code repo or writing? Yes -> it's a CANDIDATE.
3. Recommend the CANDIDATES to the ruler in one message, each with its reason, and ask each one's location and computer in the same message. Done when the ruler has picked which become endeavors, and where, or none.
4. Run Set up for each pick, with that benefit as the endeavor's heading and the location and computer from step 3.

## Set up
1. Location and computer already given -> use them. Otherwise propose where the endeavor lives: a directory or a repo link, and the computer holding it, reusing an existing one when it fits, otherwise a new directory on the ruler's machine or under /workspace. Done when the ruler confirms or corrects the location and computer.
2. Create the directory, or use the existing directory or repo link.
3. Set the `endeavor` property, in the format kingdom-ordering-system gives for an endeavor, to the computer and location confirmed in step 1, on the endeavor's heading: the benefit the ruler names, otherwise a new top-level heading in its domain's benefits file (ask the ruler for the domain and title). Done when the property is set.
4. Run hire-journeyman with the endeavor's directory name as title, that benefits file, and the directory or link and computer confirmed in step 1. Done when it returns an id.

## Retire
1. Ask the ruler which endeavor, unless they named one: a heading with an `endeavor` property. Done when you have its heading and benefits file.
2. Note the computer and location in the `endeavor` property, then remove the property from the heading. Leave the heading and its subtree where they are. Done when the property is gone.
3. It was a directory -> ask the ruler whether to move it to a different location. Yes -> move it, on that computer, to the location they name. Done when the ruler declines, or the directory is at the named location. Repo link -> skip this step.
4. Remove the entry headed `<endeavor title>_journeyman`, written the way hire-journeyman writes it, from the kingdom's `WORKERS.md`: the kingdom is the folder directly under the kos-root that holds the benefits file. Done when no such entry remains.
5. A "<endeavor title> Journeyman" bot exists -> ask the ruler to delete it in the app.
6. Report the endeavor retired.
