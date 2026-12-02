# Loop engineering: a self-study workshop for AI coding assistants

[![tests](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/actions/workflows/tests.yml/badge.svg)](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/actions/workflows/tests.yml)
[![tests on macOS](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/actions/workflows/tests-macos.yml/badge.svg)](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/actions/workflows/tests-macos.yml)

Build the harness around your coding assistant one piece at a time: an
instruction file, one check command, an approved snapshot of acceptance
tests, a loop that stops on a condition, and a reviewer that did not write the
code. The kit ships presets for Claude Code, Codex and the Cursor CLI,
plus a command adapter for other assistants. See the
[validation records](docs/validation.md) for tested versions and paths.

You start with a prompt you run by hand, The Agent Loop, and end with a coding
loop that runs unattended in your own repository.

## Start here

| You want to | Go to |
| --- | --- |
| See a full loop without an AI account | [No-account walkthrough](#no-account-walkthrough), below |
| Improve a repository today | [Quick start](#quick-start-add-a-harness-to-a-repository-you-already-have), below |
| Learn it properly | [The workbook](docs/workbook.md): Lessons 0 to 13, each ending with a checkpoint you can verify |
| Teach it | [Teaching notes](docs/workbook.md#teaching-notes) in the workbook |
| Check your answers | [The answer key](docs/answer-key.md), and worked code in `answers/` |

## No-account walkthrough

Use Git, Bash, and Python 3.10+ with `venv` on macOS or Linux. The
workshop's scripted assistant supplies prewritten changes, so you can watch
the real loop plan, build, verify, and review without an assistant CLI or API key.

**Set up a disposable project.** Clone the workshop, copy its bundled duration
parser example, and tag the committed acceptance tests as approved.

```bash
git clone https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop.git
cd loop-eng-selfworkshop

demo="$(mktemp -d)"
python3 -m venv "$demo/.venv"
source "$demo/.venv/bin/activate"
python -m pip install pytest
bash check_setup.sh --scripted

mkdir "$demo/project"
cp -R coding_loop_kit/example/. "$demo/project/"
cp coding_loop_kit/tests/fake_agent.sh "$demo/fake_agent.sh"
cd "$demo/project"
git init -q -b loop/duration
git config --local user.name "Workshop Demo"
git config --local user.email workshop-demo@example.invalid
git config --local commit.gpgsign false
git add -A
git commit -qm "Approve the acceptance tests"
git tag acceptance
```

**See the failing check.** Run `./verify.sh`. It should exit with code 1
because `duration.py` is still missing.

**Generate and approve the plan.** Read the three tasks before committing them.

```bash
FAKE=planner FAKE_COST=0 AGENT_CMD='bash ../fake_agent.sh' ./loop.sh plan
cat IMPLEMENTATION_PLAN.md
git add IMPLEMENTATION_PLAN.md
git commit -qm "Approve the plan"
```

**Build and review.** The first pass implements single units. The second adds
combined units and rejects invalid inputs. The scripted reviewer reports no findings.

```bash
FAKE=builder FAKE_COST=0 AGENT_CMD='bash ../fake_agent.sh' \
  REVIEW_AGENT_CMD='FAKE=quiet bash ../fake_agent.sh' ./loop.sh build 3
git log -3 --oneline
```

Look for `verify=FAIL` on pass 1, `verify=pass` on pass 2, then
`review 1/2` and `loop: PASSED`. The Git log shows both build commits.
Read `.loop/last_verify.txt` for the final test result and `.loop/logs/`
for the individual passes. The check and `.loop/review-result` record the
same candidate commit.

To see the same loop improve structured rules in a Markdown skill, run
`bash coding_loop_kit/skill_example/run.sh` from the workshop root.
[Skill example](coding_loop_kit/skill_example/README.md)

To run the loop on a JavaScript project whose check is `npm test`, run
`bash coding_loop_kit/node_example/run.sh`. It needs Node 18 or later.
[Node example](coding_loop_kit/node_example/README.md)

When you're ready to try this in your own project, use the quick start below
to put your real test command in `verify.sh` and document it in `AGENTS.md`.

## Quick start: add a harness to a repository you already have

You need git, bash, Python 3.10 or later and one assistant CLI, on macOS or
Linux. The workbook's [setup section](docs/workbook.md#set-up-your-machine-macos-and-linux)
installs all of them.

```bash
git clone https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop.git loop_workshop
cd loop_workshop
bash coding_loop_kit/tests/test_loop.sh      # the loop's own tests: 66 passed, 0 failed
bash coding_loop_kit/tests/test_tools.sh     # the setup and kit tools: 35 passed, 0 failed

cd /path/to/your/repository
bash /path/to/loop_workshop/check_setup.sh                    # checks the live assistant setup from this project
bash /path/to/loop_workshop/coding_loop_kit/harness_check.sh   # read-only: which rung are you on?
bash /path/to/loop_workshop/coding_loop_kit/add-to-repo.sh     # copies the loop files; never overwrites, never commits
```

Then fill in `verify.sh` and `AGENTS.md` with your project's real commands
(`add-to-repo.sh` prints a prompt you can paste to any assistant to do it),
review the files and commit them. Run `harness_check.sh` again and take the
next rung from the lesson it names. [coding_loop_kit/README.md](coding_loop_kit/README.md)
has the commands for running the loop.

The quick start gives you the files. The lessons give you the judgment: what a
spec must say, how to attack your own tests, and when a loop should stop. Do
those before you leave a loop running unattended.

## The harness ladder

Each rung is useful without the next. You can stop at any rung.

| Rung | Your repository has | What it gives you | Lesson |
| --- | --- | --- | --- |
| 1 | An instruction file: `AGENTS.md`, `CLAUDE.md` or `.cursor/rules/*.mdc` | Every session starts with your commands and rules | 6 |
| 2 | One check command: an executable `verify.sh` that runs your real tests | One definition of "acceptable", for people and assistants | 8 |
| 3 | Locked acceptance tests: `tests/acceptance/` and the git tag `acceptance` | A successful build must preserve the approved tests and the check that runs them | 3 and 9 |
| 4 | A loop with exits: `loop.sh` with its plan and build prompts | Unattended passes that stop on a condition | 4, 10 and 11 |
| 5 | A fresh-context review: `PROMPT_review.md` | A reviewer that did not write the code | 10 and 11 |
| 6 | No file: a sandbox, a budget and a rule for who reviews | Runs you can leave alone | 12 |

## What is in the repository

| Path | What it is | Needs a model? |
| --- | --- | --- |
| `docs/workbook.md` | The course: setup, the harness ladder, Lessons 0 to 13, teaching notes, sources | no |
| `docs/answer-key.md` | An answer for every exercise | no |
| `docs/validation.md` | Evidence for scripted and live paths | no |
| `docs/capstone-harness-check.md` | A worked capstone on the workshop's own shell utility | see report |
| `check_setup.sh` | Checks a Mac or Linux machine and prints the fix for anything missing | no |
| `SPEC.md`, `checker.py`, `candidates.py`, `attacks.py` | Part 1, Lessons 2 and 3: a spec, a checker and the attacks on it | no |
| `harness.py`, `scripted_agents.py`, `run_demo.py`, `test_loop.py` | Lessons 4 and 5: a loop with three exits, tested with scripted agents | no |
| `memory.py`, `llm_agent.py` | Lesson 6: notes between runs, and the loop with a real model | `llm_agent.py` only |
| `deep_agents_loop.py`, `test_deep_agents.py` | Lesson 7: the same loop in a framework, and tests of its tools against a stand-in for the library | the script only |
| `answers/` | Worked code for the Part 1 exercises, with tests | no |
| `coding_loop_kit/` | Part 2: The Agent Loop prompt, four skills, `loop.sh`, `verify.sh`, the prompts, a Python and a Node example project, and tests. See [its README](coding_loop_kit/README.md) | to run the loop |

The lessons use one Python project, so that every exercise answer could be
checked by running it. The loop itself is not tied to Python, as the Node
example shows. A second language carried through the lessons is planned:
see [Future work](docs/workbook.md#future-work).

## What has been tested, and what has not

Tested without a model: 124 automated tests and two scripted walkthroughs.
GitHub Actions runs them on Linux for every push and pull request. A second
workflow runs them on macOS (bash 3.2). It is separate because hosted Mac
runners are not always available, and a missing runner should not hide the
state of the code.

```bash
python3 -m pytest -q                         # 15 passed: the Part 1 loop and the two model scripts' own logic
python3 -m pytest -q answers/                # 8 passed: the answer key's code
bash coding_loop_kit/tests/test_loop.sh      # 66 passed: loop.sh, the file lock, verifier, presets, installer, example
bash coding_loop_kit/tests/test_tools.sh     # 35 passed: setup check, harness check, installer, and the live check with a stub
bash coding_loop_kit/skill_example/run.sh    # scripted Markdown skill walkthrough
bash coding_loop_kit/node_example/run.sh     # scripted walkthrough on a Node project
```

The [validation records](docs/validation.md) list the live CLI and skill
checks separately. To add a versioned run report, see
[CONTRIBUTING.md](CONTRIBUTING.md).

To check a preset against the assistant on your own machine, use the live
check. The first command is free. The second calls the model and prints a
record you can paste into a run report:

```bash
bash coding_loop_kit/live_check.sh claude --flags   # or codex, or cursor
bash coding_loop_kit/live_check.sh claude
```

Not yet done by anyone outside this project: the Lesson 13 capstone on their
own repository with a live assistant. If you do it, a
[capstone report](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/issues/new?template=capstone-report.md)
tells the next learner what to expect, whether your run passed or not.

## Before you run a loop

- The loop lets an assistant edit files and run commands in your repository
  without asking. Run it on a work branch (it refuses `main` and `master`),
  start with a few passes, and use a container or VM for anything you care
  about. The Cursor preset uses `--force`, which runs every action unasked.
- The loop never pushes. Passes never commit: the loop commits each pass to
  the work branch, so you can read and revert them.
- A loop spends money or quota. Bound the number of passes and wall time.
  `MAX_USD` stops new passes once the assistant's reported spend reaches
  the threshold. A pass already running can exceed it.
- The loop rejects a pass that edits the acceptance tests, `verify.sh`,
  `loop.sh`, `loop.conf` or the review prompt. List the files your checks
  depend on in `LOCKED_PATHS` so they are covered too. No lock covers code
  that behaves well only under test: review and trusted verification are for
  that.
- For unattended runs, place the verifier and approved inputs under a separate
  trust policy. See [trusted verification](coding_loop_kit/README.md#trusted-verification).
- Part 1's checker runs candidate code in a child process with a timeout. That
  contains crashes and hangs. It is not a security sandbox.

## Credits

- The Ralph loop is Geoffrey Huntley's technique. The file layout in Part 2
  follows Clayton Farr's [Ralph Playbook](https://claytonfarr.github.io/ralph-playbook).
- The topic list follows the public outline of AI Makerspace's workshop
  [Loop Engineering for FDEs](https://maven.com/aimakerspace/loop-engineering-for-fdes).
  No course material was used: every explanation, exercise and line of code
  here was written fresh.
- The workbook's [Sources](docs/workbook.md#sources) section lists the
  documentation each lesson relies on.
- Thanks to Danilo Leão and BovControl for testing the no-account walkthrough
  and sharing a scripted trial of the loop on a prompt-and-rules skill.
  [BovControl](https://bovplatform.com/about)

This is an independent project. It is not affiliated with Anthropic, OpenAI,
Cursor or AI Makerspace.

## Contributing

Run reports, fixes to flags and install steps, presets for other assistants
and `verify.sh` examples for other languages are all welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[Apache License 2.0](LICENSE).
