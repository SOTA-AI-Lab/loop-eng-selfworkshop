# Coding loop kit

Turns a good supervised prompt (The Agent Loop) into a loop that can run
unattended in your own repository, with Claude Code, Codex or Cursor.

| Path | What it is |
| --- | --- |
| baseline/agent-loop-v1.md | The starting point: The Agent Loop prompt, unchanged |
| skills/agent-loop/ | The Agent Loop v2: the same six phases, using your repository's AGENTS.md, specs and verify.sh |
| skills/loop-setup/ | Adds the loop files to a repository, filled with its real commands |
| skills/loop-setup/templates/ | The files themselves: loop.sh, verify.sh, three prompts, AGENTS.md, CLAUDE.md, loop.conf |
| skills/loop-spec/ | Writes the spec and acceptance tests, then attacks them |
| skills/loop-iteration/ | The unattended build pass as a skill |
| install-skills.sh | Copies the skills to where your assistant looks |
| harness_check.sh | Read-only: reports which rungs of the harness ladder a repository has, and the next one to add |
| add-to-repo.sh | Copies the loop files into a repository without a skill; never overwrites, never commits |
| example/ | A small Python project already set up, ready for ./loop.sh plan |
| tests/ | 32 tests for loop.sh, verify.sh, the installer and the example, and 11 for the two scripts above, with a fake assistant |

## Install the skills

    bash install-skills.sh user claude          # or: codex, cursor, or all three
    bash install-skills.sh repo codex           # into the repository in the current folder

| Assistant | Skills folder | Invoke a skill |
| --- | --- | --- |
| Claude Code | .claude/skills/ | /loop-setup |
| Codex | .agents/skills/ | $loop-setup |
| Cursor | .agents/skills/ | /loop-setup |

## See where a repository stands

Run this at the root of any git repository. It reads files and tags and changes nothing.

    bash /path/to/coding_loop_kit/harness_check.sh

| Rung | The repository has | What it gives you |
| --- | --- | --- |
| 1 | An instruction file: AGENTS.md, CLAUDE.md or .cursor/rules/*.mdc | Every session starts with your commands and rules |
| 2 | One check command: an executable, configured verify.sh | One definition of "acceptable" for people and assistants |
| 3 | Locked acceptance tests: tests/acceptance/ and the git tag `acceptance` | A successful build must preserve the approved tests |
| 4 | A loop with exits: loop.sh and its plan and build prompts | Unattended passes that stop on a condition |
| 5 | A fresh-context review: PROMPT_review.md | A reviewer that did not write the code |
| 6 | Not a file: a sandbox, a budget and a rule for who reviews | Runs you can leave alone |

The script reports rungs 1 to 5 and the next one to add. You can stop at any rung.

## Use it on a repository

In your assistant, at the repository root: run the loop-setup skill, review and
commit the files, then run the loop-spec skill for your feature. Then:

    git add -A && git commit -m "Spec and acceptance tests"
    git tag -f acceptance          # approve the committed acceptance tests
    git switch -c loop/<topic>     # the loop refuses to build on main or master
    ./loop.sh plan                 # writes IMPLEMENTATION_PLAN.md
    git add IMPLEMENTATION_PLAN.md && git commit -m "Approve plan"
    ./loop.sh build 10             # at most 10 build passes, with review if configured

`build` requires the `acceptance` tag to point to a commit with at least one
tracked, non-placeholder file under `tests/acceptance/`. It pins that commit
at startup. The tests must match it before the build can succeed, even if the
directory is removed during the run. You can run `plan` before tagging.

Without skills, or with a tool that has none, copy the files yourself and then
fill in verify.sh and AGENTS.md with your project's commands:

    cd /path/to/your/repository
    bash /path/to/coding_loop_kit/add-to-repo.sh

Stop between passes with `touch .loop/STOP`. Logs are in `.loop/logs/`.
The loop never pushes. Passes never commit; the loop commits each pass to the work branch.

## loop.sh exit codes

| Code | Meaning | What to do |
| --- | --- | --- |
| 0 | Build passed: checks pass, approved tests are intact, the plan has no open tasks, and any configured review completed with no findings | Review the branch, open a pull request |
| 2 | Build passes, `MAX_USD`, or the review budget ran out | Read the plan and logs to see which budget ran out |
| 3 | No progress for PATIENCE passes | Read .loop/last_verify.txt; fix the spec, prompt or plan |
| 4 | Stopped by you | Run ./loop.sh build again |
| 5 | A pass asked for approval | Answer in the spec or plan, delete .loop/NEEDS_APPROVAL, run again |
| 6 | The configured review could not complete | Read the reviewer logs in `.loop/logs/` |
| 1 | Setup error | Read the message |

Review is skipped if `PROMPT_review.md` is absent or `MAX_REVIEWS=0`.

## Assistants

Set `AGENT` in loop.conf or the environment. Each preset is one fresh session per pass.

| AGENT | Command for one pass | Notes |
| --- | --- | --- |
| claude | `claude -p --output-format json --permission-mode acceptEdits --allowedTools "..." --max-turns 60 --max-budget-usd 3` | Reports cost, so MAX_USD works |
| codex | `codex exec --sandbox workspace-write -` | Sandboxed to the repository; budget is the pass count |
| cursor | `agent -p --force --output-format json "$(cat)"` | --force runs every action unasked: use a container or VM |

Any other CLI: `AGENT_CMD='<command that reads the prompt on stdin>' ./loop.sh build 10`.
Use a second model as reviewer with `REVIEW_AGENT_CMD`.

## Test the kit

    bash tests/test_loop.sh        # expect: 32 passed, 0 failed
    bash tests/test_tools.sh       # expect: 11 passed, 0 failed

These tests use a fake assistant. They prove the loop's logic and that each
preset hands the prompt over the way the CLI's documentation describes. The
real claude, codex and agent commands were not run when the kit was built.
