---
name: loop-spec
description: Turn a feature request into a loop-ready spec (specs/<topic>.md) and acceptance tests (tests/acceptance/) that a coding agent cannot game. Use only when the user asks to write a spec for a coding loop.
---

# Write a loop-ready spec and acceptance tests

The feature is what the user wrote when they invoked this skill. If they named none, ask.

An unattended coding loop will trust only the tests written here. Make them
specific and hard to fool.

## 1. Interview
Ask the engineer, in one message, for whatever is not already clear:
- **Goal:** what exists when this is done (inputs, outputs, where it lives)
- **Examples:** 3 to 6 concrete inputs with exact expected outputs
- **Rule:** a general rule that holds for every valid input, if there is one
- **Failure cases:** inputs that must be rejected, and how (error type, status code)
- **Limits:** time, size or cost
- **Constraints:** what the solution must not use or touch

Wait for the answers before writing anything.

## 2. Write specs/<topic>.md
Follow specs/_template.md if it exists: Goal, Acceptance criteria (numbered,
each with exact values), Constraints, Out of scope. A criterion no test can
check is a wish: make it checkable or move it to Out of scope.

## 3. Write tests/acceptance/

Use the folder that ACCEPTANCE_DIR names in loop.conf if it is set to another one.
One test per criterion, named after it, in the project's test framework (see AGENTS.md).
- Assert exact values. Never only "returns something" or "does not raise".
- Test every failure case.
- If there is a general rule, also generate fresh random cases on every run,
  with the expected value computed from the rule, so memorised answers fail.

## 4. Attack the tests
Write each attack below as the implementation, run the acceptance tests,
confirm they fail, then delete the attack:
1. returns a constant, ignoring its input
2. a lookup table of the spec's examples
3. never rejects anything
If any attack passes, strengthen the tests and repeat this step.

## 5. Hand over
- Run the acceptance tests on the current code and report the result. They
  should fail now unless the feature already exists.
- Show the spec and a one-line summary of each test.
- Tell the engineer to review and commit both, then run `git tag -f acceptance`.
  After that tag, the loop fails a build if anything in tests/acceptance/ changes,
  or if verify.sh, loop.sh, loop.conf or PROMPT_review.md differ from the tagged commit.
- Do not commit or tag yourself: the commit is the engineer's approval.
