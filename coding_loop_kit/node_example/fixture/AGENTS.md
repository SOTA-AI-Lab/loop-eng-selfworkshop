# AGENTS.md: how to build and check this project

Every loop pass reads this file. Keep it short and operational.
Progress and status belong in IMPLEMENTATION_PLAN.md, not here.

## Commands
- Install: nothing to install (Node 18 or later, no dependencies)
- All checks (the loop runs this after every pass): ./verify.sh
- Tests only: npm test

## Layout
- Source code: src/slug.js, a CommonJS module that exports slugify
- Specs, what "done" means: specs/
- Acceptance tests, never edit: tests/acceptance/
- Never edit package.json: the loop locks it, because the check runs through it

## Learnings
