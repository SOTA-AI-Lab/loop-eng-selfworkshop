# Worked capstone for the harness checker

The workshop's own `harness_check.sh` used the Git root in its heading but looked for harness files in the caller's directory. A developer working under `src/feature/` could see rung 0 for a project that was on rung 2. The current `harness_check.sh` has this fix and a test for it. The capstone still uses the utility as it was at [7cfce45](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/tree/7cfce45bc798c3be553bbc144c685d2bafc5add7) in a disposable clone.

## Spec and checks

When run by absolute path anywhere inside a Git working tree, the command reports the same ladder as it does at the root, even when the root path has spaces. It retains the existing checks and the exit-1 diagnostic outside a Git working tree. The implementation scope is `coding_loop_kit/harness_check.sh`.

Both worktrees began at local approval commit `a8f12a6`, with the same script, spec and frozen checks. Before either run, `verify.sh` returned 1. The existing tool suite passed and the new acceptance check identified the rung 2 versus rung 0 discrepancy.

## Observations from the run

| Evidence | Supervised baseline | Live loop | Scripted loop |
| --- | --- | --- | --- |
| Execution | Codex CLI 0.169.1, gpt-6.2-sol, one initial prompt | Same CLI and model, fresh session per pass | Workshop runner using a local script for each pass |
| Result | Local solution commit `15aef45` | Plan approval `a7c4c79`, verified build `1e012e2`, reviewer timed out, exit 6 | Plan approval `8fcfcef`, build `48340d0`, scripted review, exit 0 |
| Final verification | 11 existing tool checks and the new acceptance script passed | Same frozen checks passed | Same frozen checks passed |
| Elapsed command time | 32.64 seconds | Successful planning retry took 21.32 seconds. Build and timed-out review took 97.69 seconds | Planning took 0.26 seconds. Build and review took 1.69 seconds |

The first model request during planning received HTTP 429 and hit the two-minute process timeout. A later attempt produced one task. The build passed and preserved the approved files. The fresh reviewer received another HTTP 429 and reached its 65-second pass limit. The runner returned exit 6. The scripted run applied the baseline patch and checked the scope of the diff and the approved files. This workshop development run measured command time. Hands-on time and human review effort were unmeasured.

**Recovery check.** In the disposable loop checkout, adding a comment to the approved test caused `verify.sh` to exit 1 with the changed-acceptance diagnostic. Restoring the test from `acceptance` returned verification to exit 0.

## Reproduce the fixture

Use a disposable clone with Git and Bash. The commands use the published runner from the pinned revision. That version uses `timeout` or `gtimeout` for pass deadlines. The current runner uses a Python watchdog and records review receipts for exact candidate SHAs. [Lesson 11](workbook.md#lesson-11-run-it-three-ways)

```bash
demo="$(mktemp -d)"
git clone https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop.git "$demo/source"
cd "$demo/source"
git switch --detach 7cfce45bc798c3be553bbc144c685d2bafc5add7
git config --local user.name "Workshop capstone"
git config --local user.email capstone@example.invalid
git config --local commit.gpgsign false
bash coding_loop_kit/add-to-repo.sh
```

Create `specs/harness-check-subdirectory.md` from the spec above. Fill in `AGENTS.md` with the spec path, the permitted change to `coding_loop_kit/harness_check.sh` and the instruction to run `./verify.sh` from the root. Keep the template's approval check in `verify.sh`. Replace its unconfigured line with these project commands:

```bash
run bash coding_loop_kit/tests/test_tools.sh
run bash tests/acceptance/harness-check-subdirectory.sh
```

Save the following as `tests/acceptance/harness-check-subdirectory.sh`. It creates a sample project and compares the full reports.

```bash
#!/usr/bin/env bash
set -euo pipefail
checker="$(pwd)/coding_loop_kit/harness_check.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
repo="$tmp/project with spaces"
mkdir -p "$repo/src/feature" "$tmp/outside"
git init -q "$repo"
printf '# Project instructions\n' > "$repo/AGENTS.md"
printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/verify.sh"
chmod +x "$repo/verify.sh"

(cd "$repo" && bash "$checker") > "$tmp/root.out"
grep -q 'You are on rung 2 of 5' "$tmp/root.out"
(cd "$repo/src/feature" && bash "$checker") > "$tmp/nested.out"
if ! diff -u "$tmp/root.out" "$tmp/nested.out"; then
  echo 'FAIL: the nested directory report differs from the root report'
  exit 1
fi

outside_exit=0
(cd "$tmp/outside" && bash "$checker") > "$tmp/outside.out" 2>&1 || outside_exit=$?
[ "$outside_exit" -eq 1 ]
grep -q 'inside a git repository' "$tmp/outside.out"
echo 'Nested directory acceptance checks passed'
```

Commit and tag the fixture, then fork it into two worktrees.

```bash
git add -A
git commit -m "Approve capstone spec and acceptance tests"
git tag acceptance
git worktree add -b supervised/capstone "$demo/baseline" acceptance
git worktree add -b loop/capstone "$demo/loop" acceptance
./verify.sh  # expect exit 1 and the nested directory report difference
```

In the baseline worktree give your assistant the supervised [Agent Loop prompt](../coding_loop_kit/baseline/agent-loop-v1.md) with the task brief from the spec. Review the diff, run `./verify.sh` and commit the solution. In the loop worktree use the same assistant with a fresh context, review the plan before committing it, then run a bounded build.

```bash
cd "$demo/loop"
capstone_agent='codex exec --ignore-user-config --ephemeral --sandbox workspace-write -'
AGENT_CMD="$capstone_agent" PASS_TIMEOUT=85 ./loop.sh plan
cat IMPLEMENTATION_PLAN.md  # read and edit the plan before approving
git add IMPLEMENTATION_PLAN.md
git commit -m "Approve the shell capstone plan"
AGENT_CMD="$capstone_agent" PASS_TIMEOUT=65 MAX_REVIEWS=1 ./loop.sh build 2
./verify.sh
git diff acceptance --exit-code -- tests/acceptance/ verify.sh
```

For an offline repetition after completing the supervised implementation, use a scripted assistant with `AGENT_CMD`: print a one-task plan for planning, apply the supervised diff and mark the task complete for building, and use a `REVIEW_AGENT_CMD` that exits 0 only if the production diff is confined to the target file and the approved checks are intact. Record that run as scripted in the [capstone worksheet](capstone-run.md).
