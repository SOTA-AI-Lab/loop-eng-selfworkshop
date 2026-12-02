# Validation records

The workshop supports a no-account scripted path and ships presets for
three real assistants. Each result below applies to the stated version and
path. The [run-report template](../.github/ISSUE_TEMPLATE/run-report.md)
lists the information needed for new reports.

## Scripted paths

The automated matrix runs 124 tests on Linux and macOS, plus the
[structured-skill walkthrough](../coding_loop_kit/skill_example/README.md)
and the [Node walkthrough](../coding_loop_kit/node_example/README.md).
The [duration walkthrough](../README.md#no-account-walkthrough) reproduces an
initial failing check, two scripted builds and a successful review. The
structured-skill walkthrough starts at four of six passing rules and ends
with all six passing. Both use only synthetic example data.

The [worked shell capstone](capstone-harness-check.md) records a supervised
comparison, an unattended scripted run, and what happened with a live
review. The [capstone worksheet](capstone-run.md) gives learners the same
starting-commit procedure and a place to record their own results.

## Live paths

These checks ran on 1 December 2026 using disposable copies of public
workshop fixtures.

| CLI | Environment | Evidence |
| --- | --- | --- |
| Claude Code 2.1.333 | macOS arm64, Bash 3.2, Python 3.12, `claude-sonnet-5-5` | The duration preset completed planning, one build pass, and a clean review of the verified commit. All 39 acceptance checks passed and the loop exited 0. |
| Codex CLI 0.169.1 | macOS arm64, Bash 3.2, Python 3.12, `gpt-6.2-sol` | The duration preset completed planning and reached 39 passing acceptance tests. Live review hit its deadline while the provider returned HTTP 429, and the loop exited 6. All four repo-local Codex skills were exercised separately. |
| Cursor CLI | Maintainer's Mac, 1 December 2026 | Run against the real CLI with `live_check.sh`, as reported by the maintainer. No record was kept, so the version and the result fields are not listed here. The preset calls `cursor-agent`, falls back to `agent`, and refuses an `agent` command whose version line names another tool, because Grok Build installs a command with the same name. |

The Claude Code check used the [duration fixture](../coding_loop_kit/example/README.md)
with `AGENT=claude`, `MAX_USD=4`, `PASS_TIMEOUT=100`, `VERIFY_TIMEOUT=30`,
`RUN_TIMEOUT=260`, and `MAX_REVIEWS=1`. The missing-module baseline failed.
After approving the one-task plan, `./loop.sh build 3` reported 39 passing
checks on `eb2ff4fc9d9bd8c9e344ad45f84d8ab96cc14dc3`. The review recorded
`clean` for that same SHA, and the approved tests were intact. The CLI
reported approximately $0.34 across planning, building, and review.

The Codex duration check used the documented `AGENT=codex` preset with
`PASS_TIMEOUT=100`, `VERIFY_TIMEOUT=30` and `RUN_TIMEOUT=420`. The baseline
verifier exited 1 because the module was absent. Planning produced one task.
Build pass 4 finished the plan and recorded 39 passing checks against
`2e9286e88ada71c67843734fa6209ccafad67fed`. The reviewer returned no receipt
before its deadline. The resulting exit 6 exercised the failed-review path
with a real provider and a disposable public example.

Two bounded retries used the same candidate. Both confirmed all 39 checks,
and both returned exit 6 when review reached its deadline without a receipt.

### Recorded run through a relay

On 1 December 2026 the loop at commit `a7856bf` ran the duration fixture
with a real model on Linux x86_64, Bash 5.2 and Python 3.13. The assistant
CLI in that workspace could not reach a model, so the run used the loop's
`AGENT_CMD` hook: a relay script handed each pass's prompt to a fresh Claude
Sonnet session with file and shell access to the project folder. This
checks `loop.sh` with a real model. It does not check the `claude`, `codex`
or `cursor` presets.

| Step | Observed |
| --- | --- |
| Check before the work | Exit 1, as it should |
| `./loop.sh plan` | Exit 0, five open tasks. The plan was read and approved by commit |
| `./loop.sh build 10` | Pass 1 did one task, `verify=FAIL`. Pass 2 finished the other four, `verify=pass`. Review 1 of 2 in a fresh session. `loop: PASSED`, exit 0 |
| Final commit | `b2beeee54bf9f29fddb0e377a27d7b76be5ae55c`: 39 tests pass, and the receipt reads `clean` for that SHA |
| Approved tests and locked files | Unchanged, with the shipped `LOCKED_PATHS` list in force |
| Checkout after the run | Clean |
| Spend | Not reported by the relay. The four sessions used about 274,000 tokens, of which roughly 60,000 per session was the host tool's own overhead |

A second review of the same commit by Claude Opus returned `findings`: the
second build pass had ticked the checkbox in the plan's legend line. The
loop reported "review added 1 task(s)" and, with a budget of one pass, exit
2. The plan template was reworded afterwards so that a blanket tick cannot
change its legend.

The same day's sessions ran two exercises: Lesson 6 exercise 2 with the
prompts of `llm_agent.py`, once for each criterion it cuts, and the
one-session build of Lesson 11 exercise 2. The [answer key](answer-key.md) has the results under "Run once with a
model".

### The two model scripts

The maintainer ran both Part 1 model scripts on 1 December 2026 at commit
`a493078`, on a Mac with Python 3.12.16 in a fresh conda environment and an
Anthropic API key. The output was kept.

| Script | Packages | Output |
| --- | --- | --- |
| `llm_agent.py` (Lesson 6) | anthropic 2.16.0 | `exit=passed attempts=1 tokens=690`, attempt 1 scored 33 of 33 |
| `deep_agents_loop.py` (Lesson 7) | deepagents 0.7.44, langchain 1.5.2, langgraph 1.2.25, langchain-anthropic 1.7.13 | `exit=passed submissions=1` |

Both used the model named in the scripts, `claude-sonnet-5-5`. The Deep
Agents script printed no token count at that commit. It prints one now, and
that line has only been tested with a stand-in for the package.

### Maintainer reruns with the live check

Later on 1 December 2026 the maintainer ran `coding_loop_kit/live_check.sh`
with `claude`, `codex` and `cursor` on a Mac. Those runs came after the lock,
the clean-checkout rule and `cursor-agent` detection were in place. The
maintainer reported all three as done. The printed records were not kept, so
versions, spend and review receipts are not listed. The script now saves each
record to a file, and a record pasted into a run report replaces this
paragraph.

### Codex skills

Each live skill check started in a disposable project. From that project,
the workshop's [installer](../coding_loop_kit/install-skills.sh) was invoked
by absolute path with `repo codex`. Codex 0.169.1 used workspace-write mode,
the repo-local skills, and model `gpt-6.2-sol`.

| Skill | Observed result |
| --- | --- |
| `$loop-setup` | Installed and configured a verifier that ran the fixture's real shell check and exited 0. |
| `$agent-loop` | Completed a supervised shell change and passed the frozen check. |
| `$loop-iteration` | Completed one open plan task, passed the frozen check, and left a commit summary for the runner. |
| `$loop-spec` | Wrote a specification and runnable tests. All 13 passed for a correct implementation. An unchanged starter, a constant result, an examples-only lookup, and a version that accepted invalid inputs all failed. |

The Part 1 model scripts remain optional exercises.

## Adding a live record

`coding_loop_kit/live_check.sh` produces the evidence a row in the table
above needs. It runs the duration fixture through one preset and checks the
result itself: the tests pass at the final commit, the review receipt is
`clean` for that commit, the approved files are unchanged and the checkout
is clean.

```bash
bash coding_loop_kit/live_check.sh claude --flags   # free: the preset's flags against the CLI's help text
bash coding_loop_kit/live_check.sh claude           # calls the model
bash coding_loop_kit/live_check.sh codex
ALLOW_FORCE=1 bash coding_loop_kit/live_check.sh cursor   # in a container or VM only
```

Each run prints its record and saves it as `live-check-<assistant>-<time>.md`
in the folder it was started from. The script's own tests use a stub in place
of the assistant. The maintainer has run it against all three real CLIs; see
"Maintainer reruns with the live check" above.

## Not yet covered by a recorded live run

The recorded preset checks in the table ran before five changes to the
runner: the lock on `verify.sh`, `loop.sh`, `loop.conf` and the review
prompt, the rule that a check must leave the checkout clean, Cursor
detection by `cursor-agent`, the `ACCEPTANCE_DIR` setting, and the default
list in `LOCKED_PATHS`. Scripted tests cover all five, and the relay run
above shows a real pass and a real reviewer finishing under the lock. What
is still missing is a kept record of each preset after those changes: the
maintainer reruns came after the first three and left none.

The Lesson 7 script has now run against the real package, as recorded under
"The two model scripts". A first attempt the same day stopped at the
install: the package needs Python 3.11 or later, and the shell had an older
one. The workbook now states that requirement, and both model scripts say
which Python they need. Still unmeasured: the token count of a Deep Agents
run, which the script began printing after the recorded run.
