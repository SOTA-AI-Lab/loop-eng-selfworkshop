# AGENTS.md: how to build and check this project

Every loop pass reads this file. Keep it short and operational.
Progress and status belong in IMPLEMENTATION_PLAN.md, not here.

## Commands
- Install: nothing to install (Python 3.10+ and pytest)
- All checks (the loop runs this after every pass): ./verify.sh
- Tests only: python3 -m pytest -q

## Layout
- Source code: duration.py at the repository root
- Specs, what "done" means: specs/
- Acceptance tests, never edit: tests/acceptance/

## Learnings
