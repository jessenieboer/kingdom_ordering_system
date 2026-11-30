# Querying a kingdom

Search the files, then read only the subtree you need; leave whole files unread. Run every command from the root, `cd "/workspace/<root>"`. The inbox is excluded: captures are not kingdom content until clarified.

```sh
# benefits by intent, as file:line: heading
oi() { find . -name '*.org' -not -path './inbox/*' -exec awk -v want="$1" '
  FNR==1 {h=""; hl=0}
  /^\*+ / {h=$0; hl=FNR}
  tolower($0) ~ "^[[:space:]]*:intent:[[:space:]]+" want "[[:space:]]*$" {print FILENAME ":" hl ": " h}' {} +; }
oi yes                                                                # goals and subgoals
oi maybe                                                              # dreams

og() { grep -rn --include='*.org' --exclude-dir=inbox -E "$@" .; }
og '^\*+ .*:aemelia:'                                                 # work delegated to one worker, done or not
og '^\*+ .*:@errands:'                                                # tasks in one context
og '^\*+ .*:@[^:]+:'                                                  # every heading with a context
find . -name '*.org' -not -path './inbox/*' -exec awk '           # open delegated tasks: worker <TAB> endeavor location (- for none) <TAB> file:line: heading
  FNR==1 {delete e}
  /^\*+ / {l=index($0," ")-1; for(k in e) if(k+0>=l) delete e[k]; hl=l
    if($2!="DONE" && match($0,/[[:space:]]:([^[:space:]:]+:)+[[:space:]]*$/)){
      n=split(substr($0,RSTART,RLENGTH),t,":"); loc="-"; m=0
      for(k in e) if(k+0<l && k+0>m){m=k+0; loc=e[k]}
      for(i=1;i<=n;i++) if(t[i]~/^[^@[:space:]]/) print t[i] "\t" loc "\t" FILENAME ":" FNR ": " $0}}
  /^[[:space:]]*:endeavor:/ {e[hl]=$2}' {} + | sort
find . -name '*.org' -not -path './inbox/*' -exec awk '           # endeavors: endeavor heading -> content location
  /^\*+ / {h=$0; hl=FNR}
  /^[[:space:]]*:endeavor:/ {print FILENAME ":" hl ": " h " -> " $2}' {} +
find . -name vision.txt -not -path './inbox/*'                        # every domain vision
find . -mindepth 1 -type d -not -path './inbox*'                      # kingdoms and regions
grep -n '^\*' Household/Property/Property.org                         # one file's outline

# one heading's subtree (a goal's or an endeavor's tasks), from its line number S
awk -v s=S 'NR<s{next} {if(match($0,/^\*+ /)){l=RLENGTH-1; if(NR==s)L=l; else if(l<=L)exit} print NR": "$0}' Household/Property/Property.org
```

Read a `vision.txt` whole; it is short free-form text.

## Delegated tasks

Courier's lookup: the open-delegated-tasks query lists headings without `DONE` that carry a worker tag (a tag without `@`), each with its worker and the location of the nearest endeavor heading above it (`-` means none). The worker's entry is in that endeavor's `courier.md`, or else in `<root>/courier.md`. A heading's checkboxes are its steps and go with it. Done when every open delegated task is listed under its worker.
