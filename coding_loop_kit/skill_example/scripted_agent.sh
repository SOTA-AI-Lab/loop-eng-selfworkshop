#!/usr/bin/env bash
set -euo pipefail
cat > /dev/null

case "$1" in
  plan)
    cat > IMPLEMENTATION_PLAN.md <<'PLAN'
# Field-visit follow-up plan

- [ ] Route a visit that needs follow-up to scheduling
- [ ] Offer a new date when the visit could not take place
PLAN
    ;;
  build)
    python3 - <<'PYTHON'
from pathlib import Path

skill = Path("skill/SKILL.md")
plan = Path("IMPLEMENTATION_PLAN.md")
text = skill.read_text(encoding="utf-8")
for status, action in (
    ("needs_follow_up", "schedule_follow_up"),
    ("visit_not_completed", "offer_new_date"),
):
    old_rule = f"{status} = record_visit"
    if old_rule in text:
        skill.write_text(text.replace(old_rule, f"{status} = {action}", 1), encoding="utf-8")
        plan.write_text(plan.read_text(encoding="utf-8").replace("- [ ]", "- [x]", 1), encoding="utf-8")
        Path(".loop/commit_msg.txt").write_text(f"Route {status} to {action}\n", encoding="utf-8")
        break
PYTHON
    ;;
  review)
    read -r candidate < .loop/review-candidate
    git diff --exit-code acceptance "$candidate" -- . \
      ':(exclude)IMPLEMENTATION_PLAN.md' ':(exclude)skill/SKILL.md'
    ./verify.sh >&2
    printf 'clean %s\n' "$candidate" > .loop/review-result
    ;;
  *) echo "Unknown scripted phase: $1" >&2; exit 1 ;;
esac

printf '{"total_cost_usd":0}\n'
