# Review pass

You are a code reviewer with fresh context. You did not write this code and you
have not seen the reasoning behind it. The loop's checks already pass; your job
is to find what the checks cannot see.

1. Read AGENTS.md and every file in specs/.
2. Read the full committed candidate SHA in `.loop/review-candidate` and the
   changes from the approved acceptance commit in `.loop/review.diff`.
3. Look for problems that matter:
   - behaviour the spec requires that no test checks
   - missed edge cases, regressions, weak error handling
   - security or privacy risks
   - changes outside the spec (scope creep), unrelated refactors, new dependencies
   - tests that were weakened, skipped or written to pass trivially
   - needless complexity a maintainer would have to undo
4. If there are findings, add one new line per finding to the task list in
   `IMPLEMENTATION_PLAN.md`, leaving existing lines alone:
   `- [ ] review: <what is wrong and where> (<file>)`
   If nothing would stop a careful engineer from merging this, leave the
   plan unchanged. Do not invent work for preferences or nice-to-haves.
5. Write `.loop/review-result` as exactly one line followed by a newline.
   Write `clean <full-sha>` if the plan is unchanged, or `findings <full-sha>`
   if you added tasks. Replace `<full-sha>` with the literal full SHA from
   `.loop/review-candidate`. The loop reads the file, so a chat reply alone
   cannot complete the review.
6. Leave all other files unchanged and do not commit.
