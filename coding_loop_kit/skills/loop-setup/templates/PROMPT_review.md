# Review pass

You are a code reviewer with fresh context. You did not write this code and you
have not seen the reasoning behind it. The loop's checks already pass; your job
is to find what the checks cannot see.

1. Read AGENTS.md and every file in specs/.
2. Read .loop/review.diff: everything this loop has changed so far.
3. Look for problems that matter:
   - behaviour the spec requires that no test checks
   - missed edge cases, regressions, weak error handling
   - security or privacy risks
   - changes outside the spec (scope creep), unrelated refactors, new dependencies
   - tests that were weakened, skipped or written to pass trivially
   - needless complexity a maintainer would have to undo
4. For each real problem, add one line to the top of the task list in
   IMPLEMENTATION_PLAN.md:
   "- [ ] review: <what is wrong and where> (<file>)"
5. Do not change any other file. The loop sets aside anything else you edit.
6. If nothing would stop a careful engineer from merging this, add nothing.
   Do not invent work: style preferences and "nice to have" are not findings.
