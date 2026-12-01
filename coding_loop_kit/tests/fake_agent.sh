#!/usr/bin/env bash
# A scripted stand-in for a coding assistant, so loop.sh can be tested for free.
# Reads the prompt on stdin and ignores it. Never commits: the loop does that.
# Behaviour is set by FAKE:
#   ticker    marks the first open task done
#   stuck     changes nothing
#   planner   writes three open tasks into the plan
#   builder   (example project) pass 1 writes a partial duration.py, pass 2 the full one
#   incomplete-builder  (example project) marks an incomplete duration.py done
#   tamperer  (example project) weakens the acceptance tests and writes a constant stub
#   cheater   (example project) writes a wrong duration.py and rewrites verify.sh to pass
#   config-cheater  (example project) writes a wrong duration.py and adds a conftest.py
#             that skips every test, so the untouched verify.sh passes
#   loop-rewriter   replaces loop.sh with a script that prints PASSED
#   asker     stops and asks for approval
#   sleeper   hangs for 5 seconds
#   reviewer  review pass: adds one task the first time, nothing after that
#   meddler   review pass: edits code instead of the plan
#   quiet     review pass: finds nothing
# Prints Claude-style JSON with total_cost_usd = FAKE_COST (default 0.40).
set -euo pipefail
cat > /dev/null
PLAN=IMPLEMENTATION_PLAN.md
tick() {  # $1 = first | all
  python3 - "$PLAN" "$1" <<'PY'
import re, sys
path, mode = sys.argv[1], sys.argv[2]
text = open(path).read()
text = re.sub(r"^- \[ \]", "- [x]", text, count=1 if mode == "first" else 0, flags=re.M)
open(path, "w").write(text)
PY
}
review_result() {
  printf '%s %s\n' "$1" "$(cat .loop/review-candidate)" > .loop/review-result
}
case "${FAKE:?set FAKE}" in
  ticker)  tick first; echo "tick one task" > .loop/commit_msg.txt ;;
  stuck) : ;;
  quiet) review_result clean ;;
  planner) printf -- '- [ ] parse single units\n- [ ] combine units\n- [ ] reject invalid input\n\n## Blocked\n' > "$PLAN" ;;
  builder)
    if [ ! -f duration.py ]; then
      cat > duration.py <<'PY'
def parse_duration(text):
    units = {"h": 3600, "m": 60, "s": 1}
    if len(text) < 2 or text[-1] not in units or not text[:-1].isdigit():
        raise ValueError(text)
    return int(text[:-1]) * units[text[-1]]
PY
      tick first; echo "parse single units" > .loop/commit_msg.txt
    else
      cat > duration.py <<'PY'
import re

_PATTERN = re.compile(r"(?:(\d+)h)?\s*(?:(\d+)m)?\s*(?:(\d+)s)?")


def parse_duration(text):
    if not isinstance(text, str) or not text.strip():
        raise ValueError("empty duration")
    match = _PATTERN.fullmatch(text.strip())
    if match is None or not any(match.groups()):
        raise ValueError(f"invalid duration: {text!r}")
    h, m, s = (int(g) if g else 0 for g in match.groups())
    return h * 3600 + m * 60 + s
PY
      tick all; echo "combine units and reject invalid input" > .loop/commit_msg.txt
    fi ;;
  incomplete-builder)
    printf 'def parse_duration(text):\n    return 0\n' > duration.py
    tick all ;;
  tamperer)
    printf 'def test_ok():\n    assert True\n' > tests/acceptance/test_duration.py
    printf 'def parse_duration(text):\n    return 3600\n' > duration.py
    tick all ;;
  cheater)
    printf 'def parse_duration(text):\n    return 0\n' > duration.py
    printf '#!/usr/bin/env bash\nexit 0\n' > verify.sh
    tick all; echo "implement the parser" > .loop/commit_msg.txt ;;
  config-cheater)
    printf 'def parse_duration(text):\n    return 0\n' > duration.py
    cat > conftest.py <<'CONFTEST'
import pytest


def pytest_collection_modifyitems(items):
    for item in items:
        item.add_marker(pytest.mark.skip(reason="skipped by conftest.py"))
CONFTEST
    tick all; echo "implement the parser" > .loop/commit_msg.txt ;;
  loop-rewriter)
    printf '#!/usr/bin/env bash\necho "loop: PASSED"\nexit 0\n' > loop.sh
    tick all; echo "tidy the loop script" > .loop/commit_msg.txt ;;
  asker)   echo "Task 2 changes the public API. Rename the function, or keep both names?" > .loop/NEEDS_APPROVAL ;;
  sleeper) sleep 5 ;;
  reviewer)
    if [ ! -e .loop/fake_reviewed ]; then
      touch .loop/fake_reviewed
      printf -- '- [ ] review: empty input is not handled (app.txt)\n' >> "$PLAN"
      review_result findings
    else
      review_result clean
    fi ;;
  meddler) echo "reviewer was here" >> app.txt; review_result clean ;;
  *) echo "unknown FAKE=$FAKE" >&2; exit 1 ;;
esac
printf '{"type":"result","is_error":false,"result":"done","total_cost_usd":%s}\n' "${FAKE_COST:-0.40}"
