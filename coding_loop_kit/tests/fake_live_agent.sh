#!/usr/bin/env bash
# Stand-in for one live assistant in the tests of live_check.sh. It works out
# which pass the loop is running and plays that part with fake_agent.sh:
# review when a candidate is waiting for its receipt, plan when the plan has
# no tasks, build otherwise. FAKE_LIVE_BUILD picks another build behaviour.
here="$(cd "$(dirname "$0")" && pwd)"
if [ -f .loop/review-candidate ] && [ ! -f .loop/review-result ]; then
  mode=quiet
elif grep '^- \[' IMPLEMENTATION_PLAN.md >/dev/null 2>&1; then
  mode="${FAKE_LIVE_BUILD:-builder}"
else
  mode=planner
fi
FAKE="$mode" exec bash "$here/fake_agent.sh"
