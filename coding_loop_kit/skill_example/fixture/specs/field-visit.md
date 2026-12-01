# Field-visit follow-up

Choose one action for a synthetic visit status.

| Status | Action |
| --- | --- |
| `completed` | `record_visit` |
| `needs_follow_up` | `schedule_follow_up` |
| `visit_not_completed` | `offer_new_date` |
| Missing or unfamiliar status | `review_manually` |

Implement the mapping in the fenced `rules` block in `skill/SKILL.md`. Keep the
existing completed-visit and default behaviour. The scorer and cases live in
`tests/acceptance/` and are approved before the loop starts.
