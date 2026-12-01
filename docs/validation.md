# Validation records

The workshop supports a no-account scripted path and ships presets for
three real assistants. Each result below applies to the stated version and
path. The [run-report template](../.github/ISSUE_TEMPLATE/run-report.md)
lists the information needed for new reports.

## Scripted paths

The automated matrix runs 120 tests on Linux and macOS, plus the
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

The recorded checks in the table ran before five changes to the runner: the
lock on `verify.sh`, `loop.sh`, `loop.conf` and the review prompt, the rule
that a check must leave the checkout clean, Cursor detection by
`cursor-agent`, the `ACCEPTANCE_DIR` setting, and the default list in
`LOCKED_PATHS`. Scripted tests cover all five. The maintainer reruns came
after the first three and left no record. A recorded run should confirm that
a real pass and a real reviewer finish under the lock: the reviewer writes
`.loop/review-result` and may add tasks to the plan, and neither file is
locked.

The Lesson 7 script is optional. It has tests of its own tools against a
stand-in for the `deepagents` package, and has not been run against the real
package or a model.
