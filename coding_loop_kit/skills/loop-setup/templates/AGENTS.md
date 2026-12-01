# AGENTS.md: how to build and check this project

Every loop pass reads this file. Keep it short and operational.
Progress and status belong in IMPLEMENTATION_PLAN.md, not here.

## Commands
- Install: <command>
- All checks (the loop runs this after every pass): ./verify.sh
- Tests only: <command>
- Lint and typecheck: <command>

## Layout
- Source code: <path>
- Specs, what "done" means: specs/
- Acceptance tests, never edit: tests/acceptance/

## Learnings
<!-- One line per thing a pass had to discover about building or testing. Delete lines that stop being true. -->
