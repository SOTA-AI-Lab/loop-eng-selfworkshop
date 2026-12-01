# Coding loop kit

Turns a supervised prompt (The Agent Loop) into a loop for your own repository.
See the [validation records](../docs/validation.md) for the CLI versions and
paths tested with real assistants.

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
| live_check.sh | Checks a preset against the assistant on your machine and prints a record for a run report |
| example/ | A small Python project already set up, ready for ./loop.sh plan |
| [node_example/](node_example/README.md) | A Node project and a scripted walkthrough: the same loop with `npm test` as the check |
| [skill_example/](skill_example/README.md) | A scripted walkthrough that improves structured rules in a Markdown skill |
| trusted/ | Reference external verifier for the duration example |
| tests/ | 66 loop and verifier tests and 35 setup and kit tool tests |

## Install the skills

    bash install-skills.sh user claude          # or: codex, cursor, or all three
    bash install-skills.sh repo codex           # into the repository in the current folder

| Assistant | Skills folder | Invoke a skill |
| --- | --- | --- |
| Claude Code | .claude/skills/ | /loop-setup |
| Codex | .agents/skills/ | $loop-setup |
| Cursor | .agents/skills/ | /loop-setup |

## See where a repository stands

Run this anywhere inside a git repository. It reads files and tags and changes nothing.

    bash /path/to/coding_loop_kit/harness_check.sh

| Rung | The repository has | What it gives you |
| --- | --- | --- |
| 1 | An instruction file: AGENTS.md, CLAUDE.md or .cursor/rules/*.mdc | Every session starts with your commands and rules |
| 2 | One check command: an executable, configured verify.sh | One definition of "acceptable" for people and assistants |
| 3 | Locked acceptance tests: tests/acceptance/ and the git tag `acceptance` | A successful build must preserve the approved tests and the check that runs them |
| 4 | A loop with exits: loop.sh and its plan and build prompts | Unattended passes that stop on a condition |
| 5 | A fresh-context review: PROMPT_review.md | A reviewer that did not write the code |
| 6 | Not a file: a sandbox, a budget and a rule for who reviews | Runs you can leave alone |

The script reports rungs 1 to 5 and the next one to add. You can stop at any rung.

## Use it on a repository

In your assistant, at the repository root: run the loop-setup skill, review and
commit the files, then run the loop-spec skill for your feature. Then:

    git add -A && git commit -m "Spec and acceptance tests"
    git tag -f acceptance          # approve the tests, and lock the files that judge the work
    git switch -c loop/<topic>     # the loop refuses to build on main or master
    ./loop.sh plan                 # writes IMPLEMENTATION_PLAN.md
    git add IMPLEMENTATION_PLAN.md && git commit -m "Approve plan"
    ./loop.sh build 10             # at most 10 build passes, with review if configured

`build` requires the `acceptance` tag to point to a commit with at least one
tracked, non-placeholder file under `tests/acceptance/`. It pins that commit
at startup. The tests must match it before the build can succeed, even if the
directory is removed during the run. You can run `plan` before tagging.

## Locked files

In the default mode the tag also locks the files that decide what "done"
means: `verify.sh`, `loop.sh`, `loop.conf` and `PROMPT_review.md`. A build
fails with "locked files changed" if one of them differs from the tagged
commit, so a pass cannot pass by editing its own gate. `loop.sh` is read
whole before it runs, so a pass cannot change the loop that is running.

- For one run, set a value in the environment: `MAX_USD=5 ./loop.sh build`.
- To change a locked file, commit the change and move the tag with
  `git tag -f acceptance` before the next build. Move it only between
  builds: the review covers the changes since the tagged commit.
- Your checks depend on files the loop does not know about. `loop.conf`
  ships with the usual pytest and JavaScript test settings in
  `LOCKED_PATHS`. A name on that list that does not exist yet cannot be
  created by a pass. Add the files your own check depends on, separated by
  spaces, for example `package.json` or a `Makefile`. Each entry is a git
  pathspec relative to the repository root. `harness_check.sh` shows which
  locked files exist, and says so when none does.
- The approved tests do not have to live in `tests/acceptance/`. Set
  `ACCEPTANCE_DIR` in `loop.conf` to the folder your project uses, written
  from the repository root. To install with another folder from the start:
  `ACCEPTANCE_DIR=spec/acceptance bash /path/to/coding_loop_kit/add-to-repo.sh`.
  A `verify.sh` copied before this setting existed names the folder on its
  own line: change it there too.

The lock has limits. It covers the paths it is given, and nothing stops
code that behaves well only under test. A tampered `loop.sh` also cannot be
trusted to check itself on the next run. For runs nobody watches, use
trusted verification, below.

A check must also leave the checkout as it found it. If `verify.sh` leaves a
file that git does not ignore, the loop stops with exit 1 and names it: add
that output to `.gitignore` or write it outside the repository.

Without skills, or with a tool that has none, copy the files yourself and then
fill in verify.sh and AGENTS.md with your project's commands:

    cd /path/to/your/repository
    bash /path/to/coding_loop_kit/add-to-repo.sh

Stop before the next assistant call with `touch .loop/STOP`. The loop commits
build changes to the work branch before verifying that exact commit. The
verified SHA and test output are in `.loop/last_verify.txt`. Assistant logs
are in `.loop/logs/`.

## Trusted verification

The classroom loop runs the checkout's `verify.sh`, protected by the lock
above. For a separate
verification boundary, run a copy of the loop from a maintainer-controlled
location. Set both of these in the operator's environment:

- `TRUSTED_VERIFY` is an absolute path to an executable outside the assistant's
  checkout. It receives the repository root, candidate commit SHA, and approved
  acceptance commit SHA as three separate arguments.
- `TRUSTED_ACCEPTANCE_SHA` is the full commit SHA the maintainer recorded at
  approval. The candidate's local `acceptance` tag must still point there.

For the duration fixture, set `TRUSTED_VERIFY` to the protected copy of
`trusted/duration-verify.sh`. The reference loads the candidate's
`duration.py` at the committed SHA and the approved tests at the separately
pinned SHA. It runs them with its own pytest configuration. Trusted mode takes
runner settings from the operator's environment and skips the checkout's
`loop.conf` and `VERIFY_CMD`. That includes `ACCEPTANCE_DIR`: set it in the
environment when the approved tests are not in `tests/acceptance/`. If
`MAX_REVIEWS` is positive, it also takes
the review prompt from the approved commit. A missing or empty approved
prompt stops the run before launching the assistant.

Launch the protected runner from the candidate directory. For example, with
`workshop` pointing to a maintainer-controlled checkout and `approved_sha`
holding the independently recorded approval:

```bash
TRUSTED_VERIFY="$workshop/coding_loop_kit/trusted/duration-verify.sh" \
  TRUSTED_ACCEPTANCE_SHA="$approved_sha" AGENT=codex \
  bash "$workshop/coding_loop_kit/skills/loop-setup/templates/loop.sh" build 5
```

Keep the runner, verifier, dependencies, and approval value out of the
assistant's writable scope. Run candidate code in an isolated environment
without secrets or access to the verifier's publishing identity. The directory
location alone supplies no isolation. Inspect the verified SHA and
`.loop/review-result` before shipping the branch.

## Deadlines and review results

Python 3.10+ bounds assistant commands and verification. The defaults are
`PASS_TIMEOUT=1800`, `VERIFY_TIMEOUT=300`, and `RUN_TIMEOUT=3600` seconds.
The run budget bounds the assistant and verifier deadlines. `MAX_USD` is a
threshold on reported spend for launching another assistant call, including
review. A call that has already started can take spend above the threshold.

A configured reviewer must write exactly one newline-terminated record to
`.loop/review-result`. Use `clean <full-sha>` when there are no findings or
`findings <full-sha>` when adding open review tasks. Read the exact SHA from
`.loop/review-candidate`. A missing, malformed, or mismatched receipt fails
the review. A custom reviewer supplied by `REVIEW_AGENT_CMD` follows the same
contract.

## loop.sh exit codes

| Code | Meaning | What to do |
| --- | --- | --- |
| 0 | Build passed: checks pass, approved tests are intact, the plan has no open tasks, and any configured review completed with no findings | Review the branch, open a pull request |
| 2 | A pass, deadline, spend, or review budget ran out | Read the plan and logs to see which budget ran out |
| 3 | No progress for PATIENCE passes | Read .loop/last_verify.txt; fix the spec, prompt or plan |
| 4 | Stopped by you | Run ./loop.sh build again |
| 5 | A pass asked for approval | Answer in the spec or plan, delete .loop/NEEDS_APPROVAL, run again |
| 6 | The configured review could not complete | Read the reviewer logs in `.loop/logs/` |
| 1 | Setup error, including a check that changed the checkout | Read the message |
| 130 | Interrupted with Ctrl-C | Inspect the current branch and logs before restarting |

Set `MAX_REVIEWS=0` to skip review. The classroom path also skips review
when `PROMPT_review.md` was absent at startup.

## Assistants

Set `AGENT` in loop.conf or the environment. Each preset is one fresh session per pass.

| AGENT | Command for one pass | Notes |
| --- | --- | --- |
| claude | `claude -p --output-format json --permission-mode acceptEdits --allowedTools "..." --max-turns 60 --max-budget-usd 3` | Reported spend counts toward `MAX_USD` |
| codex | `codex exec --sandbox workspace-write -` | Uses workspace-write. Bound passes and wall time. |
| cursor | `cursor-agent -p --force --output-format json "$(cat)"` | --force runs every action unasked: use a container or VM. The loop uses `agent` when that is the Cursor CLI's only name, and refuses an `agent` command that reports itself as another tool |

Any other CLI: `AGENT_CMD='<command that reads the prompt on stdin>' ./loop.sh build 10`.
Use a second model as reviewer with `REVIEW_AGENT_CMD`.

### Check a preset on your machine

These tools change often, and the tests here use a scripted assistant. Two
commands tell you whether a preset still fits the version you have:

    bash live_check.sh claude --flags    # free: are the preset's flags in the CLI's help text?
    bash live_check.sh claude            # calls the model: plan, build and review on the example

Use `codex` or `cursor` in place of `claude`. The full run copies the example
to a scratch folder, runs the loop through the preset, then checks the result
itself: the tests pass at the final commit, the review receipt is `clean` for
that commit, the approved files are unchanged and the checkout is clean. It
prints a record with versions, settings and the loop's status lines, and no
prompt, code or credentials. The record is also saved in the folder you ran
the script from, as `live-check-<assistant>-<time>.md`, which git ignores.
Paste it into a "Run report" issue.

The full run spends money or quota. The Claude Code run in
[docs/validation.md](../docs/validation.md) reported about $0.34. It stops at
`MAX_USD` (4 here) and after `--passes` build passes (5). For Cursor, run it
in a container or VM and add `ALLOW_FORCE=1`, because the preset runs every
action without asking.

## Test the kit

    bash tests/test_loop.sh        # expect: 66 passed, 0 failed
    bash tests/test_tools.sh       # expect: 35 passed, 0 failed
    bash skill_example/run.sh      # expect: 6 skill cases passed
    bash node_example/run.sh       # expect: 15 Node tests passed (needs Node 18 or later)

These tests use scripted assistants and stub CLI binaries. See the
[validation records](../docs/validation.md) for live setup and run evidence.
