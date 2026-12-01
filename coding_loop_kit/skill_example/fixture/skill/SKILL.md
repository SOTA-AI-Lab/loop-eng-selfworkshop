---
name: field-visit-follow-up
description: Choose the next action from a synthetic field-visit status.
---

# Field-visit follow-up

Read the status and return the action assigned to it in the rules below. Use
`default` for a missing or unfamiliar status. The input values are synthetic.

```rules
completed = record_visit
needs_follow_up = record_visit
visit_not_completed = record_visit
default = review_manually
```
