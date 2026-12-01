# Capstone run worksheet

Use this worksheet for the [supervised baseline](workbook.md#lesson-0-your-baseline-the-agent-loop-prompt) and the [capstone](workbook.md#lesson-13-capstone-a-loop-on-your-own-repository). Save a copy outside the project working tree. The [worked shell capstone](capstone-harness-check.md) shows what the evidence can look like.

## Before you build

- Task brief and scope:
- Pre-feature project commit:
- Supervised branch and loop branch:
- Assistant, model and CLI version:
- Operating system, relevant tool versions and verification command:
- Approved spec and acceptance commit:
- The intended missing-feature failure you saw before making changes:

Start both branches with the same project code. Keep the Lesson 0 implementation on its supervised branch. Develop the spec, tests and loop files on the loop branch while the feature is still missing. Save the final spec and checks in the commit you tag `acceptance`.

To compare the original Lesson 0 run, test its result with the approved checks from the loop branch. If you materially changed the task after Lesson 0, record that difference. For a matched comparison, repeat the supervised run in a fresh session on a branch from the approved pre-feature commit and give it the same final task brief. Keep the assistant/model and other settings the same where practical.

## Verify both results

In the loop checkout, run `./verify.sh` after the last pass and save its exit code and output. To verify the original supervised result, use a temporary worktree so your saved branch stays intact. From the same Git repository, substitute your supervised result SHA:

```bash
approved="$(git rev-parse 'refs/tags/acceptance^{commit}')"
scratch="$(mktemp -d)"
git worktree add --detach "$scratch/supervised" <supervised-result-sha>
git -C "$scratch/supervised" restore --source="$approved" --staged --worktree -- verify.sh tests/acceptance/
if ! git -C "$scratch/supervised" diff --cached --quiet; then
  git -C "$scratch/supervised" commit -m "Apply the approved capstone checks"
fi
(cd "$scratch/supervised" && ./verify.sh)
```

If your checks also depend on fixtures or configuration outside `tests/acceptance/`, use the same versions in both worktrees. Record a failed verification as a result. To compare two completed solutions, both must pass the same checks.

## Record what happened

| Measurement | Supervised run | Loop run |
| --- | --- | --- |
| Starting and ending commits | | |
| Setup time, including spec and test preparation | | |
| Hands-on time, including prompts, plan approval, debugging and final review | | |
| Elapsed run time, including waiting | | |
| Human follow-up prompts after the initial instruction | | |
| Manual checks you performed | | |
| Verification exit code and test results | | |
| Passes, review result and tool-reported usage | | |
| Assistance you needed to proceed | | |

Use elapsed time and hands-on time as separate measurements. Record the setup time once if both runs shared it. Count actual interventions, including changes made after a review. Treat one comparison as evidence for that task and setup.

## Evidence to keep

- The starting commit, approved spec and checks, plan approval commit, and final solution commits.
- One failing verification with its diagnosis and the final passing output.
- The review receipt for the verified candidate SHA and any changes the review prompted.
- One point where the instructions helped or stalled you, and the change you made to proceed.

Share a concise run report if you can. Review logs and diffs for private material before sharing.
