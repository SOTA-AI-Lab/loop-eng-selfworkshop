# Answer key

Answers for the exercises in the [workbook](workbook.md).

Try each exercise before you read its answer. Lessons 0 and 13 have no exercises; their checkpoints are the check.

Each answer starts with one of four labels:

- **Checked:** the result came from running the code in the companion folder.
- **Open:** there is no single answer. The text says what a good one looks like.
- **Run once with a model:** the result came from one real model run on 1 December 2026. Models differ and change, so treat it as one data point and compare it with yours. The [validation records](validation.md#recorded-run-through-a-relay) say how the run was made.
- **Needs a model:** it depends on a real assistant run that has not been made. The text says what to expect.

Worked code for the Part 1 exercises is in `answers/solutions.py`. Run its tests from the `loop_workshop` folder with `python3 -m pytest -q answers/`.

## Lesson 1: The harness idea

**The exercise (what you checked by eye between prompts).** Open. A good list holds concrete checks you could repeat: "ran the tests", "opened the page and looked for the banner", "compared the totals with last month's file", "re-read the diff for unrelated edits". Every item you can write as a command belongs in `verify.sh`. Every item that needs your eyes is either a missing test or a job for the review pass. If your list says only "looked fine", the task has no checker yet, and that is the first thing to build.

## Lesson 2: Writing a spec

1. **Open.** Split the sentence into claims a test can run. For "fast": "any valid input returns in under 2 seconds", which is criterion 6. For "robust": name the bad inputs and the error, as criterion 5 does. The pattern is to replace each adjective with a number, or with a named input and its exact result.
2. **Checked**, as code in Lesson 3's second answer. The new criterion: "`2d` gives 172800, and days come first: `1d2h` gives 93600." Three other places must change with it:
   - criterion 2: the unit order becomes d, h, m, s
   - criterion 4: the formula gains `d*86400`
   - criterion 5: add a wrong-order case such as `1h1d` and a repeated unit such as `1d1d`

   If you add only the new line, the general rule and the invalid list still describe the old function. A checker built from them would reject a correct solution.

## Lesson 3: Attacking your checker

1. **Checked.** A correct solution that also does something else gets through. `SIDE_EFFECT_ATTACK` in `answers/solutions.py` returns the right values and writes a file, and the real checker accepts it. So do versions that import `socket` or write to stderr. Only printing to stdout is caught. The checker looks at return values, so the spec's constraints ("no reading files, no network") are never checked. Fix it in two layers:
   - a static check of the source, `constraint_violations` in the solutions file: imports outside an allowlist, and calls to `open`, `exec` or `print`
   - real isolation in a container for anything that matters, because code can hide a call from a static check
2. **Checked.** Three changes to `checker.py`:
   - `VALUE_CASES`: add `("2d", 172800)` and `("1d2h", 93600)`
   - `_random_cases`: add a days part worth 86400
   - `ERROR_CASES`: add `"1h1d"` and `"1d1d"`

   `test_days_rule` applies them. A days-aware solution passes, all five attacks still fail, and the old correct solution now fails. That last result is the point: when the spec changes, yesterday's correct code must fail.
3. **Checked.** The lookup table gets through. It memorises the six fixed examples and raises ValueError for everything else, which also satisfies every error case. Fixed examples can always be memorised. Cases generated fresh from the general rule cannot.

## Lesson 4: A harness with three exits

1. **Checked.** See `run_loop` in `answers/solutions.py`. `LoopResult` gains `elapsed_seconds`, `run_loop` gains `max_seconds`, and the loop compares elapsed time with the limit before each attempt. When time is up it returns with the default exit, budget exhausted. Check before the attempt, not after, so you never pay for an attempt you will discard. This cannot interrupt a call that hangs. That needs a timeout on the call itself, which `loop.sh` has as `PASS_TIMEOUT`.
2. **Checked.** No run changes its exit. The stuck agent still ends with no progress, after 2 attempts instead of 4. The converging runs are untouched, because every attempt beats the one before. For a scripted agent that is a saving. For a real model it is usually too strict: the first answer for Lesson 5 shows one lower score ending a run that would have passed on the next attempt.
3. **Open.** A good answer makes two points. The agent is the party being checked, so letting it end the loop removes the check. And "done" must mean the same thing on every run, which only a program outside the agent can guarantee.

## Lesson 5: Scripted agents

1. **Checked.** A script that scores about 11, then 26, then 1, then 33 passes on attempt 4. The drop to 1 counts as one stale attempt, and patience is 3. With patience 1 the same script ends with no progress at attempt 3. Progress is measured against the best score so far, so a dip is tolerated for as long as patience lasts.
2. **Checked.** Treat a failed call as a failed attempt. Catch the exception, record an attempt with score 0 and the error as its feedback, and let the existing exits decide. An agent that crashes on every call after the first ends with no progress at attempt 4. This keeps three exits and survives a brief API error. One exception: when the very first call fails before any work, stop at once, because that is a setup problem. `loop.sh` does this.
3. **Checked.** See `test_time_budget_triggers_the_budget_exit`. The scripted agent sleeps 0.2 seconds per call and would pass on its third call. Run with `max_seconds=0.3`, the test asserts the budget exit, no third attempt, and at least 0.3 seconds elapsed. On a fast machine that is 2 attempts. On a slow one it can be 1, because the checker's time counts too. Written before the code, it fails with a TypeError, because `max_seconds` does not exist yet.

## Lesson 6: Memory, and a real model

1. **Checked.** With the scripted agent, `python3 run_demo.py` takes three attempts with empty notes and one with notes from the first run. The second run receives the reminder about valid combined durations and the required error for invalid input. **Optional model exercise.** Record attempts and total tokens on both runs. A model may pass on the first try both times: one real run with `claude-sonnet-5-5` and empty notes passed in one attempt with 690 tokens. Notes make the prompt longer, so compare both measures.
2. **Run once with a model.** With criterion 3 cut, Claude Sonnet's first attempt scored 24 of 33. It wrote a strict parser, as criterion 5 asks, and a strict parser rejects a space nobody told it to allow. The next prompt carried the checker's lines, such as `parse_duration('1h 30m') raised ValueError, expected 5400`. The second attempt allowed spaces and scored 33 of 33. The run then saved one line to `notes.md`: "Valid combined durations (hours, minutes, seconds, optional spaces) must not raise." So the feedback carried the missing requirement in one round, and the notes carry it into the next run.

   With criterion 5 cut instead, the first attempt scored 33 of 33. The model matched the whole string against one pattern and raised `ValueError` for anything else, so `""`, `"abc"`, `"30m1h"`, `"1h1h"` and `"90"` were all rejected without the spec asking. A capable model often adds the validation a careful engineer would. It cannot guess a decision that could go either way, such as whether spaces are allowed.

   The checker still enforces criterion 5, and that part is **checked**: a solution that adds up whatever units it finds scores 26 of 33, with feedback lines such as `parse_duration('abc') returned 0, expected ValueError`. Keep requirements in the spec so the first attempt can use them, and do not count on the model to guess them.
3. **Checked.** See `run_loop` in `answers/solutions.py`. It gains `max_tokens` and reads `agent.tokens_used` before each attempt, returning with budget exhausted once the limit is reached. `ModelAgent` already counts tokens. The test uses a scripted agent that adds 1000 tokens per call: with `max_tokens=2000` it stops after 2 attempts.

## Lesson 7: The same loop in Deep Agents

1. **Run once with a model.** Both versions passed at the first try with `claude-sonnet-5-5`: `llm_agent.py` in one attempt and 690 tokens, `deep_agents_loop.py` in one submission, on deepagents 0.7.44. Your own code shrinks, as expected: about 70 lines in `deep_agents_loop.py` against about 105 in `harness.py` and `llm_agent.py` together, because the `for` loop, the prompt building and the code extraction disappear.

   The token half is still an expectation. The Deep Agents script printed no count when it was run, and prints one now. Expect a larger number than 690, because the framework's system prompt, planning and tool calls are overhead on a small task. The balance shifts on tasks that need the agent to explore files, where the framework's tools start to earn their cost.
2. **Checked** for the first half, and now a test in `test_deep_agents.py`. Calling `submit_solution` seven times with a wrong answer gives: call 4 returns "No progress in the last attempts. Stop now.", calls 5 to 7 return "The loop has ended. Stop and report.", and the attempt count stays at 4. For the second guard, Deep Agents returns a LangGraph graph, and LangGraph caps the steps of a run with `recursion_limit`. Pass it in the config: `agent.invoke({...}, {"recursion_limit": 50})`. LangGraph's own default is 25, and it raises an error when the cap is hit. See [the LangGraph docs](https://docs.langchain.com/oss/python/langgraph/errors/GRAPH_RECURSION_LIMIT). This half was not run.
3. **Open.** Example: "False finish: the final message says done, but the last `submit_solution` result in the log is not PASSED." A good sentence says where to look and what to compare, so a teammate can check it without reading the whole log.

## Lesson 8: Set up a loop in a repository

1. **Open.** Common gaps are lint and typecheck (the first draft of `verify.sh` often runs tests only), a build step, integration tests that need a database or another service, and environment variables that exist only in CI. Add whatever runs in a minute or two. Leave slow suites to CI and say so in `AGENTS.md`, because a pass runs `verify.sh` many times.
2. **Checked.** The exit code is 1. On the example, all checks passing gives 0 and one failing test gives 1. If you see 0 with a broken test, your test command is not wired through `run`, or the command does not exit non-zero when a test fails.
3. **Open.** Expect the pass to spend turns finding the command: reading `package.json` or the Makefile, trying a guess, perhaps running a slower or wrong suite. If it finds the right one, the build prompt tells it to add a line under Learnings in `AGENTS.md`, so the file repairs itself. Until then every pass pays the same discovery cost, because passes share no memory.

## Lesson 9: Specs and acceptance tests the agent cannot game

1. **Open.** One to three is typical, and they are usually qualities: "clear error messages", "performant", "secure". If none moved, check that every remaining criterion has an exact value. If most moved, the feature is not ready for a loop yet.
2. **Checked.** `./verify.sh` exits 1 and reports a change under `tests/acceptance/` relative to the tagged commit. Restore the file and verify again. The change diagnostic goes away. The underlying feature checks still report their own results.
3. **Checked.** Two attacks get through the example's tests:
   - code that is right only while pytest is running (`if "pytest" in sys.modules`) and returns 0 otherwise
   - code that is right only inside the ranges the random cases use, and returns -1 for `500h`

   No test can catch the first, since the code behaves perfectly under test. Both are obvious to anyone who reads the diff. That is the job of the review pass in Lesson 11: tests check behaviour, and a reviewer checks intent.
4. **Checked.** The pass that rewrites `verify.sh` ends the run with exit 2 after its one pass. The terminal shows `verify=FAIL`, and `.loop/last_verify.txt` reads "FAIL: locked files changed since the approved commit: verify.sh", followed by the command that restores the file. The pass that adds `conftest.py` ends the same way, with "locked files changed since the approved commit: conftest.py", because `loop.conf` ships with that name in `LOCKED_PATHS`. With `LOCKED_PATHS=off`, the same pass reaches `loop: PASSED` with exit 0. Its `last_verify.txt` ends with `39 skipped`: `verify.sh` is unchanged, and pytest obeys the new file.

   That second run is where any project stands whose test settings are not on the list. A lock protects the paths you thought of. A pass could still add a `conftest.py` in a folder the list does not name, or write code that detects the test run. Review and trusted verification exist for those.

## Lesson 10: Write the loop prompts

1. **Open.** A good plan orders tasks by dependency, keeps each one small enough for a single pass, and maps every task to a criterion. On the example a sensible order is single units, then combined units and spaces, then invalid input. Note that `verify.sh` runs every acceptance test, so it stays red until the last task is done. That is normal, and it is why the loop also counts ticked tasks as progress.
2. **Open.** The unattended edition drops several v1 rules. Three worth discussing:
   - "Use parallel agents, worktrees or separate sessions only when tasks are independent." Right to drop: a pass does one task, and parallelism is the harness's decision.
   - "Run the application or exercise the affected workflow." Right to drop only if that workflow is covered by `verify.sh`.
   - "Preserve backward compatibility." Debatable. It is a project constraint, so it belongs in the spec's Constraints or in `AGENTS.md`, where every pass and the reviewer will read it.

   The rule for any dropped line: turn it into a file or a check, or add it back as a sign.
3. **Open.** Example: "Never add a dependency to make a test pass. Write the reason under Blocked instead." A good sign is one line, names a file, a command or a check, and states the rule without the story behind it.

## Lesson 11: Run it three ways

1. **Checked.** In the no-account walkthrough, three plan tasks become two build commits, followed by one fresh-context review and exit 0. The terminal shows `verify=FAIL` on the first pass and `verify=pass` on the second. Match the candidate in `.loop/last_verify.txt` to the clean receipt in `.loop/review-result`. For a live assistant, record the result you get and use reported cost if available. One real run with Claude Sonnet planned five tasks and finished them in two build passes and one clean review, with exit 0.
2. **Run once with a model.** Claude Sonnet did both builds from the same approved plan of five tasks.

   | | `loop.sh build 10` | One session with the goal text |
   | --- | --- | --- |
   | Sessions | 4: plan, two build passes, review | 1 |
   | Result | Exit 0, 39 tests pass | Goal met, 39 tests pass |
   | Commits | 2, one per pass, each with its own message | None: one uncommitted diff |
   | Review | A fresh session returned `clean` for the final commit | None |
   | Tokens | About 274,000 across the four sessions | About 65,000 |

   The first build pass did one task and left `verify=FAIL`. The second finished the other four. The one session wrote the whole file in one round. Each session carried a fixed overhead of roughly 60,000 tokens from the tool that hosted it, so read the token row as a ratio: on a task this small the loop cost about four times as much, because every pass starts by reading the same files again. The one session was a model session given the goal text from Lesson 11, not the `/goal` command, so no second model judged the condition.

   The loop's advantage grows with the number of tasks: one session keeps accumulating context, while each pass starts clean.
3. **Checked.** Exit code 2. The loop runs out of passes after one. Exit 3 needs `PATIENCE` passes in a row without progress, and this single pass made progress by ticking a task.
4. **Run once with a model.** The second reviewer found something the first let pass. Claude Sonnet built the code and did the first review. It returned `clean`, and mentioned in passing that the plan's legend line had been reworded. Claude Opus reviewed the same commit and returned `findings` with one task: the second build pass had ticked the checkbox in the plan's legend along with the four tasks, so the legend read `"- [x] task" is open`. The diff confirms it. No test checks that line and the spec does not cover it, which is what a reviewer is for. Both reviewers also noticed that tabs and line breaks are accepted between parts where the spec mentions spaces, and both judged it too small to block a merge. Neither listed style preferences.

   The plan template has since been reworded so that a blanket tick cannot change its legend. In general, a second model has different blind spots. The findings worth having are about behaviour the spec requires and no test checks, and about changes outside the spec. Finding nothing on a small task is fine. If the reviewer lists style preferences, tighten `PROMPT_review.md`. `MAX_REVIEWS` already limits the back-and-forth.

## Lesson 12: Operate and tune it

1. **Open.** Three places hold the answer:
   - `git log --oneline`: what each pass did and whether the check passed
   - `git show --stat <commit>`: which files a pass changed
   - `.loop/logs/*-build-N.out`: the pass's own report

   For cost, read `total_cost_usd` in each log with Claude Code. Codex logs hold the final message and no dollar figure, and Cursor's docs show no cost field. If you cannot answer from these three places, the Report section of your build prompt needs work.
2. **Checked** for the loop's side, with the scripted assistant. First surprise: a criterion added to the spec alone changes nothing. The loop still ended with PASSED, because no test checks the new line. Add an acceptance test for it and retag. Then the trail runs like this:
   - `verify.sh` fails, and `.loop/last_verify.txt` names the failing test
   - each pass tries up to three times, then should write a line under Blocked in the plan
   - once the other tasks are ticked, nothing more counts as progress, and the loop exits 3 after `PATIENCE` passes

   A pass may instead write `.loop/NEEDS_APPROVAL` and stop the loop with exit 5. That is the better outcome when the new criterion contradicts an old one. To make a criterion truly impossible, contradict an existing one: for example "`90` gives 90", against criterion 5.
3. **Open.** Example:
   - Only tasks with locked acceptance tests and a plan that a person has committed.
   - Only in a container or VM with no production credentials, on a `loop/` branch, with pass and dollar limits set.
   - A person reviews the branch and opens the pull request. Nothing merges or deploys unattended.
4. **Checked.** The loop prints "using trusted verifier", the pass gets `verify=FAIL`, and the run ends with exit 2. `.loop/last_verify.txt` ends with `38 failed, 1 passed`. The verifier copied the candidate's `duration.py` and the approved test file into a scratch folder and ran them with its own pytest configuration, so the `conftest.py` in the checkout was never read. In default mode with `LOCKED_PATHS=off`, the same pass reached `loop: PASSED`. For your own project, a good answer names at least the verifier, the test runner's configuration, the approved SHA and the loop script.
