# Planning pass

You are one pass of an automated loop, in PLANNING mode. You have no memory of
earlier passes. Everything you need is in files.

1. Read AGENTS.md, every file in specs/, and IMPLEMENTATION_PLAN.md.
2. Compare the specs with the code. Search the code before deciding that
   something is missing.
3. Rewrite the task list in IMPLEMENTATION_PLAN.md as a checklist:
   - one task per line, written "- [ ] <task>", most important first
   - each task small enough to build and check in one pass
   - keep lines already marked "- [x]"; remove tasks that are no longer needed
   - keep the "## Blocked" section
4. Do not write or change code. Do not commit: a human approves the plan by
   committing it.
5. Stop when the plan is written.
