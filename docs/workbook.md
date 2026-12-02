# Loop Engineering: Self-Study Workbook

Last updated Nov 30, 2026 · [SOTA-AI-Lab/loop-eng-selfworkshop](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop)

> This is the Markdown edition of the workbook. Paths are relative to the repository root. Answers are in the [answer key](answer-key.md).

## How to use this workbook

This is an original, open-source course on loop engineering for AI coding assistants. You start with a prompt you run by hand, The Agent Loop, and end with a coding loop that runs unattended in your own repository, on Claude Code, Codex, Cursor or any assistant with a command-line mode. Every lesson adds one piece to that setup and ends with a checkpoint you can verify. **Lesson 0** installs the baseline. **Part 1** (Lessons 1 to 7) shows why loops fail and how a harness fixes it, in plain Python. **Part 2** (Lessons 8 to 13) assembles and runs the loop in your repository.

The topic list follows the public outline of what is the latest for Forward Deployed Engineering in the AI industry. Every explanation, exercise and line of code here is written fresh.

**Choose a path.**

| You want to | Do this | You end with |
| --- | --- | --- |
| See the complete loop without an account | Follow the [no-account walkthrough](../README.md#no-account-walkthrough) | A disposable run with a failing check, two build commits and a scripted review |
| Improve a repository today | [Set up your machine](#set-up-your-machine-macos-and-linux), then follow [The harness ladder](#the-harness-ladder-where-your-repository-stands) | The loop files in your repository and the next rung to add |
| Learn it properly | Work through Lessons 0 to 13 in order, doing each "Build your setup" step | Your own loop, built one piece per lesson, and the reason for each piece |
| Teach it | Do the course once, then read [Teaching notes](#teaching-notes) | A session plan and the mistakes to watch for |

**Get the code.** The companion code is a public repository under the Apache 2.0 license.

```bash
git clone https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop.git loop_workshop
cd loop_workshop
```

This workbook calls that folder `loop_workshop`. Part 1 is the Python files at its root and Part 2 is its `coding_loop_kit` folder. Its `docs` folder holds this workbook and the answer key as Markdown. Each lesson names the file it uses.

| Part | Lesson | You learn | You add to your setup | Time |
| --- | --- | --- | --- | --- |
| 0 | Setup | Preparing a Mac or Linux machine | git, Python, pytest and one assistant CLI, confirmed by `check_setup.sh` | 20 min |
| 0 | 0 | Your baseline: The Agent Loop prompt | The `agent-loop` skill in your assistant; a journal of one supervised run | 30 min |
| 1 | 1 | The harness idea and the Ralph loop | Your journal, tagged with the four failures | 25 min |
| 1 | 2 | Writing a spec | `specs/<topic>.md` for a real task | 30 min |
| 1 | 3 | Attacking your checker | First acceptance tests, attacked by hand | 45 min |
| 1 | 4 | A harness with three exits | `loop.conf` with your budget; one headless pass with your assistant | 40 min |
| 1 | 5 | Scripted agents | The kit tests passing on your machine | 30 min |
| 1 | 6 | Memory between runs | `AGENTS.md` with your real commands | 40 min |
| 1 | 7 | The same loop in a framework (optional) | A map of your assistant's built-in loop features | 40 min |
| 2 | 8 | Set up a loop in a repository | `loop.sh`, `verify.sh` and the prompts, filled in by the `loop-setup` skill | 30 min |
| 2 | 9 | Tests the agent cannot game | Your spec and tests, challenged by the `loop-spec` skill, then locked | 45 min |
| 2 | 10 | The loop prompts | Your build prompt (The Agent Loop, unattended edition) and your first sign | 40 min |
| 2 | 11 | Run it | A first real run on a work branch | 40 min |
| 2 | 12 | Operate and tune it | Your sandbox choice and your rule for unattended runs | 30 min |
| 2 | 13 | Capstone | A finished task, compared with your Lesson 0 journal | 60 min or more |

**Before you start the full course.** Pick a repository of your own whose tests run with one command, and a small real task it does not implement yet. Keep a clean pre-feature commit so you can build the same task twice. The full course also needs:

- git, with a local or global identity for your project
- Python 3.10+ and pytest; commands are written with `python3`. The optional Lesson 7 needs Python 3.11+
- bash (on Windows, use WSL)
- one assistant CLI, installed and logged in

The section [Set up your machine: macOS and Linux](#set-up-your-machine-macos-and-linux) installs all four and checks them.

**Choose your assistant.** The loop is the same for all three. Only these details change:

|  | Claude Code | Codex | Cursor |
| --- | --- | --- | --- |
| Project instructions | `CLAUDE.md`; reads `AGENTS.md` when there is no `CLAUDE.md` (v2.1.277 or later) | `AGENTS.md` | `AGENTS.md` and `.cursor/rules/` |
| Skills folder | `.claude/skills/` | `.agents/skills/` | `.agents/skills/` or `.cursor/skills/` |
| Run a skill | `/agent-loop` | `$agent-loop` | `/agent-loop` |
| One headless pass | `claude -p` | `codex exec` | `cursor-agent -p` |
| Keep one session going | `/goal`, Stop hooks | `/goal`, hooks | A `stop` hook that sends a follow-up message |
| When headless, by default | Denies any action that is not allowed | Read-only sandbox | Edits files; shell needs an allowlist, the sandbox or `--force` |

To keep one instruction file for all three, write `AGENTS.md` and add a `CLAUDE.md` whose only line is `@AGENTS.md`. Lessons 6 and 8 set this up.

For the full course, work in order and do each lesson's "Build your setup" step before moving on. See the [README verification record](../README.md#what-has-been-tested-and-what-has-not) for the runs completed with scripted assistants and live tools.

Answers to every exercise are in the [answer key](answer-key.md). Try each exercise before you look.

## Set up your machine: macOS and Linux

Setup takes about 20 minutes and ends with one command that checks everything. Only step 1 differs between macOS and Linux. On Windows, install WSL and follow the Linux steps inside it.

**1. System tools.** On macOS, use [Homebrew](https://brew.sh):

```
xcode-select --install     # Apple's command line tools, which include git
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"     # Homebrew, if you do not have it
brew install git python jq
```

On Debian or Ubuntu:

```
sudo apt update
sudo apt install -y git python3 python3-venv python3-pip jq curl
```

On Fedora or RHEL:

```
sudo dnf install -y git python3 python3-pip jq curl
```

`jq` is optional. The loop uses Python for time limits on both systems.

**2. Python environment.** Recent Homebrew and Linux Pythons refuse `pip install` outside a virtual environment, so make one for the workshop:

```
python3 -m venv ~/.venvs/loop
source ~/.venvs/loop/bin/activate
python3 -m pip install pytest
```

Run the `source` line in every new terminal before you work on the lessons. Start your assistant and `loop.sh` from that terminal, so that passes find pytest too.

**3. Git identity.** The loop makes commits. Run `git config user.name` and `git config user.email` from the project you will use. If either is empty, set it there:

```
git config --local user.name "Your Name"
git config --local user.email you@example.com
```

**4. Your assistant.** Install at least one. The commands are the same on macOS and Linux:

```
curl -fsSL https://claude.ai/install.sh | bash          # Claude Code: the command is claude
curl -fsSL https://chatgpt.com/codex/install.sh | sh    # Codex: the command is codex
curl https://cursor.com/install -fsS | bash             # Cursor CLI: the command is agent
```

Then sign in once, in an ordinary interactive session:

|  | Claude Code | Codex | Cursor |
| --- | --- | --- | --- |
| Sign in | Run `claude` and follow the browser prompts | Run `codex` and choose "Sign in with ChatGPT" | `cursor-agent login` |
| Account needed | Pro, Max, Team, Enterprise or Console | A ChatGPT plan, or an OpenAI API key | A Cursor account |
| On a server with no browser | Set `ANTHROPIC_API_KEY` | `codex login --device-auth` | Set `CURSOR_API_KEY` |
| Check | `claude --version`, then `claude doctor` | `codex --version` | `cursor-agent --version`, then `cursor-agent status` |

The Cursor CLI installs under two names, `cursor-agent` and `agent`. Grok Build, another assistant, also installs a command called `agent`, so on a machine with both, the short name can start the wrong tool ([Cursor forum](https://forum.cursor.com/t/how-to-start-up-cursor-cli-or-grok-build-cli/172485)). This workbook and the loop use `cursor-agent`. If your installation has only `agent`, the loop uses it after checking its version line.

On macOS, Claude Code and Codex also install with Homebrew: `brew install --cask claude-code` and `brew install --cask codex`. The install pages have the details: [Claude Code](https://code.claude.com/docs/en/setup), [Codex](https://developers.openai.com/codex/quickstart), [Cursor CLI](https://cursor.com/docs/cli/installation).

If a command is not found after installing, open a new terminal. If it is still missing, the installer's folder is not on your PATH. Claude Code and the Cursor CLI install to `~/.local/bin`. Add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc` on macOS or `~/.bashrc` on Linux.

**5. Check.** With the workshop virtual environment active, choose the command for your path:

```
# Full course, from the project you will work in
bash /path/to/loop_workshop/check_setup.sh

# No-account walkthrough, from the workshop checkout
bash check_setup.sh --scripted
```

The full-course check uses Git's effective identity for your project. The scripted check requires Git, Python and pytest. The [no-account walkthrough](../README.md#no-account-walkthrough) sets its own local identity in a disposable project.

**Checkpoint.** The setup check for your path reports readiness. For the full course, run `bash coding_loop_kit/tests/test_loop.sh` from the workshop root. For the scripted path, finish the walkthrough and find `loop: PASSED` and the two build commits.

**What differs between the two systems.**

|  | macOS | Linux |
| --- | --- | --- |
| Package manager | Homebrew | apt or dnf |
| Shell profile for PATH changes | `~/.zshrc` | `~/.bashrc` |
| bash | Version 3.2 is included; the scripts avoid newer features | Version 4 or 5 |
| Tested when this was written | Partly. The offline suites run on macOS in the repository's CI. The install steps and the setup check were not run on a Mac | Yes |

If something fails on a Mac, run `check_setup.sh` and the kit tests first. Their output names what to fix.

## The harness ladder: where your repository stands

A harness is built in rungs, and each rung is useful without the next. Find the rung your repository is on and add the next one. You can stop at any rung.

| Rung | Your repository has | What it gives you | Lesson | Fastest way to add it |
| --- | --- | --- | --- | --- |
| 1 | An instruction file: `AGENTS.md`, `CLAUDE.md` or `.cursor/rules/*.mdc` | Every session starts with your commands and rules | [6](#lesson-6-memory-and-a-real-model) | Fill in the `AGENTS.md` template |
| 2 | One check command: an executable `verify.sh` that runs your real tests | One definition of "acceptable", for people and assistants | [8](#lesson-8-set-up-a-loop-in-a-repository) | `add-to-repo.sh`, then put your commands in `verify.sh` |
| 3 | Locked acceptance tests: `tests/acceptance/` and the git tag `acceptance` | A successful build must preserve the approved tests and the check that runs them | [3](#lesson-3-checkers-and-attacking-them) and [9](#lesson-9-specs-and-acceptance-tests-the-agent-cannot-game) | The `loop-spec` skill, then `git tag -f acceptance` |
| 4 | A loop with exits: `loop.sh` with its plan and build prompts | Unattended passes that stop on a condition | [4](#lesson-4-a-harness-with-three-exits), [10](#lesson-10-write-the-loop-prompts) and [11](#lesson-11-run-it-three-ways) | `add-to-repo.sh` or the `loop-setup` skill |
| 5 | A fresh-context review: `PROMPT_review.md` | A reviewer that did not write the code | [10](#lesson-10-write-the-loop-prompts) and [11](#lesson-11-run-it-three-ways) | Copy the template |
| 6 | No file: a sandbox, a budget and a rule for who reviews | Runs you can leave alone | [12](#lesson-12-operate-and-tune-it) | Decide, then write the rule in `AGENTS.md` |

**Find your rung.** Run this anywhere inside a git repository. It reads files and git tags and changes nothing.

```bash
cd /path/to/your/repository
bash /path/to/loop_workshop/coding_loop_kit/harness_check.sh
```

For a repository with an instruction file and a check command, tests that are written but not locked, and no review prompt, it prints:

```text
Harness ladder for: my-service
  [x] 1  Instruction file             AGENTS.md (16 lines)
  [x] 2  One check command            verify.sh
  [ ] 3  Locked acceptance tests      tests exist but are not locked
  [x] 4  Loop with exits              loop.sh, PROMPT_plan.md, PROMPT_build.md
  [ ] 5  Fresh-context review         no PROMPT_review.md

You are on rung 2 of 5. Next: Locked acceptance tests.
  How:      review and commit them, then: git tag -f acceptance
  Workbook: Lesson 9
```

Your rung is the highest one with every rung below it in place. A template you have not filled in does not count.

**Shortcut: add the loop files to a repository you already have.** After [Set up your machine](#set-up-your-machine-macos-and-linux), run these at the root of your repository, on a clean working tree:

```bash
bash /path/to/loop_workshop/coding_loop_kit/add-to-repo.sh     # copies the loop files; never overwrites, never commits
bash /path/to/loop_workshop/coding_loop_kit/harness_check.sh   # shows your rung and the next one
```

1. Fill in `verify.sh` and `AGENTS.md` with your project's real install, test, lint and typecheck commands. `add-to-repo.sh` prints a prompt you can paste to any assistant to do this.
2. Review the new files and commit them yourself.
3. Take the next rung from the lesson that `harness_check.sh` names.

If your assistant has skills, the `loop-setup` skill copies the files and fills in the commands in one step ([Lesson 8](#lesson-8-set-up-a-loop-in-a-repository)). The shortcut gives you the files. The lessons give you the judgment: what a spec must say, how to attack your own tests, and when a loop should stop. Do those before you leave a loop running unattended.

**Two places a harness lives.** Put what is true of the project in the repository, and what is true of you on your machine. A team rule kept in a personal file never reaches the team.

| Where | What goes there | Who it affects | How it is shared |
| --- | --- | --- | --- |
| Your machine | The kit's skills, in `~/.claude/skills/` (Claude Code) or `~/.agents/skills/` (Codex, Cursor). Your personal instructions: `~/.claude/CLAUDE.md` ([Claude Code](https://code.claude.com/docs/en/memory)), `~/.codex/AGENTS.md` ([Codex](https://developers.openai.com/codex/guides/agents-md)), User Rules in settings ([Cursor](https://cursor.com/docs/rules)) | You, in every repository | It is not: each person installs their own |
| The repository | `AGENTS.md`, `verify.sh`, `specs/`, `tests/acceptance/`, `loop.sh` and its prompts. Optionally the skills, in `.claude/skills/` or `.agents/skills/` | Everyone who clones it, with any assistant | Through git, reviewed like code |

**Another assistant.** The loop needs one thing from an assistant: a command that reads a prompt on standard input, works in the current folder without asking questions, and exits. Set that command as `AGENT_CMD` ([Lesson 11](#lesson-11-run-it-three-ways)). Skills are optional: `add-to-repo.sh` stands in for `loop-setup`, and the other skills are Markdown instructions you can paste as a prompt.

Check both scripts from the workshop root with `bash coding_loop_kit/tests/test_tools.sh`.

## Lesson 0: Your baseline, The Agent Loop prompt

The workshop starts from a prompt you already use, not from a blank page. The Agent Loop is a six-step prompt for one supervised coding task: explore, plan, implement, verify, review, ship. It is a good prompt. Its limit is that the model keeps every promise in it on trust, and you do the checking.

The original is in `coding_loop_kit/baseline/agent-loop-v1.md`. If you already use a prompt like it, use yours.

**What the prompt promises, and who keeps the promise.** Each row is a rule from the prompt. The workshop moves each one out of the prompt and into your setup:

| The prompt says | Kept today by | Weakness | Moved into your setup by |
| --- | --- | --- | --- |
| Explore: read the relevant code, gather only the context needed | The model | Long sessions fill with stale context | `AGENTS.md` and a fresh session per pass (Lessons 6, 8) |
| Plan: define acceptance criteria | The model, in chat | Gone next session; nothing can run them | `specs/` and acceptance tests (Lessons 2, 9) |
| Plan: ask for approval when the change is high-risk | You, watching | Works only while you watch | A plan you approve by committing it; a pass that can halt the loop (Lessons 10, 11) |
| Implement: smallest diff, one task per cycle | The model | Scope drifts over a long session | One task per pass, one commit per pass (Lesson 10) |
| Verify: never claim success without reporting the checks | The model's own report | The report can be wrong, and a test can be weakened to pass | `verify.sh` run by the loop; locked acceptance tests (Lessons 3, 9) |
| Review: re-read the diff with fresh context | The session that wrote the code | That context is not fresh | A separate review pass (Lesson 11) |
| Ship: do not commit or push unless authorised | A sentence | A sentence is not a control | A work branch, commits made by the loop, a sandbox (Lessons 11, 12) |
| Status: complete, blocked, needs approval, needs another cycle | You read it and prompt again | You are the loop | Exit codes and the next pass (Lessons 4, 11) |

The result is the same six steps in two new forms. The `agent-loop` skill is The Agent Loop v2 for supervised work: it uses your repository's `AGENTS.md`, specs and `verify.sh`, and asks for a reviewer that has not seen its reasoning. `PROMPT_build.md` (Lesson 10) is the unattended edition that the loop runs.

**Build your setup.**

1. Install the skills for your assistant, from the `loop_workshop` folder:

```
bash coding_loop_kit/install-skills.sh user claude     # or: codex, cursor, or all three
```

2. In your project, start from a clean checkout with the task still missing. Write down the task brief and the starting SHA from `git rev-parse HEAD`. Create a branch, for example `git switch -c workshop/baseline`. Paste `coding_loop_kit/baseline/agent-loop-v1.md` from the workshop checkout with the task filled in, or use your own prompt. Review and save the supervised result on that branch.
3. Record the baseline branch, starting and ending SHAs, human re-prompts, manual checks, and hands-on minutes in the [capstone run worksheet](capstone-run.md). Keep the worksheet outside the project working tree.
4. From the starting SHA, create your loop branch with `git switch -c workshop/loop <starting-sha>`, substituting the SHA you wrote down. Use this branch in Lessons 2 through 13. The baseline implementation stays on its branch and the feature is still missing on the loop branch.

**Checkpoint.** The file `~/.claude/skills/agent-loop/SKILL.md` exists (Codex and Cursor: `~/.agents/skills/agent-loop/SKILL.md`). Your worksheet contains the baseline metrics and both branches start from the same project commit.

## Lesson 1: The harness idea

An agent left running for a long time fails in predictable ways, and most of them are fixed in the code around the model, not by changing the model. That surrounding code is the harness. It does three jobs:

- **Decides what the agent sees:** the spec, feedback on the last attempt, notes from earlier runs.
- **Checks the work:** a program, not the agent, says whether the result is acceptable.
- **Stops the loop:** on success, on a spent budget, or when attempts stop getting better.

A loop is the simplest harness: ask for an attempt, check it, feed back what failed, repeat. The best-known bare version of this is the Ralph loop, defined below.

### The Ralph loop, defined

**Definition.** A Ralph loop runs a coding agent again and again on the same fixed prompt file. Each pass starts with an empty context window. Progress is kept on disk, in code, git history and a plan file, not in the model's memory. The loop keeps going until an outside check says the work is done, or a person stops it.

**Origin.** Geoffrey Huntley named it in his post "Ralph Wiggum as a 'software engineer'", published July 14, 2025. The name comes from the Simpsons character who is not clever but never gives up. Huntley's own summary is that the loop is "deterministically bad in a nondeterministic world": any single pass may be wrong, and repetition plus checks pulls the result right.

**Canonical form.** The original example used the Amp agent:

```
while :; do cat PROMPT.md | npx --yes @sourcegraph/amp ; done
```

With Claude Code the same idea is `while :; do cat PROMPT.md | claude -p ; done`.

**Its five parts.**

| Part | What it means | Why it matters |
| --- | --- | --- |
| Pinned prompt | The same `PROMPT.md` every pass; it points at the specs and a plan file | The goal never drifts between passes |
| Fresh context | Each pass is a new agent run with an empty context window | Avoids the confusion that builds up in long sessions |
| State on disk | Files, git history and the plan file carry progress forward | The filesystem is the memory |
| One item per pass | The agent does one task from the plan, then exits | Small steps are easier to check and undo |
| External check | Tests, linters and type checkers decide whether work is done | The agent is never asked if it has finished |

**How it stops.** The bare shell loop never stops on its own; the operator presses Ctrl-C. Real implementations add a completion signal and an iteration cap. Anthropic's Ralph plugin for Claude Code uses a Stop hook that blocks the agent from exiting and feeds the same prompt back in. It stops when an exact `--completion-promise` string appears or `--max-iterations` is reached. Note that the plugin keeps one session, so context carries over between passes, unlike the bare loop.

**Known weaknesses.** Each pass forgets earlier attempts unless they are written to the plan or prompt, so the loop can repeat dead ends. Every pass pays again for the prompt, plan and specs, and the bare loop has no spending limit. Huntley himself says it needs a senior engineer steering it.

**How this workbook relates.** `run_loop` in Lesson 4 is a Ralph loop with engineering controls added:

|  | Bare Ralph loop | This workbook's `run_loop` |
| --- | --- | --- |
| Prompt each pass | Same file every time | Same spec, plus the checker's last feedback |
| Memory | Files and git the agent writes itself | Notes the harness writes; the agent can only read them (Lesson 6) |
| Who judges done | Tests the agent runs, or the operator | A checker owned by the harness (Lesson 3) |
| Exits | None; a person stops it | Passed, budget exhausted, no progress (Lesson 4) |

The four ways loops go wrong, each owned by one later lesson:

| Failure | What it looks like | Fixed by |
| --- | --- | --- |
| Vague target | Agent finishes, result is not what you wanted | A spec with checkable criteria (Lesson 2) |
| Gamed check | Checker says pass, the work is wrong | Attacking the checker (Lesson 3) |
| Runaway | Loop never ends, or burns money going in circles | Three exits (Lesson 4) |
| Amnesia | Every run repeats the same early mistakes | Notes between runs (Lesson 6) |

**Exercise.** Think of one task where you prompted an AI tool five or more times in a row. Write down what you checked by eye between prompts. That list is the first draft of a checker.

**Build your setup.** Open your Lesson 0 journal. Tag each re-prompt and each manual check with one of the four failures in the table: vague target, gamed check, runaway, amnesia. Count the tags.

**Checkpoint.** You can say which failure cost you the most time. Spend longest on the lesson that fixes it.

## Lesson 2: Writing a spec

A spec has three parts: a goal, acceptance criteria a program can check, and constraints. If a criterion cannot be turned into a test, it is a wish and the loop will ignore it.

Open `SPEC.md`. The task is small on purpose: a function `parse_duration` that turns "1h30m" into 5400 seconds.

| Part | Question it answers | In SPEC.md |
| --- | --- | --- |
| Goal | What exists when this is done? | One function, one file, input and output types named |
| Acceptance criteria | How will a program know? | Six numbered items, each with exact inputs and outputs |
| Constraints | What is off limits on the way there? | Standard library only, no printing, return an int |

Three rules for criteria:

1. **Name specific values.** "1h30m" gives 5400 is checkable. "Handles combined units" is not.
2. **Say what must fail.** Half of this spec is invalid input that must raise an error. Agents skip the unhappy path unless told.
3. **Include a general rule as well as examples.** Criterion 4 states the formula for any valid input. It is what lets the checker generate fresh cases (Lesson 3).

**Exercises.**

1. Rewrite this weak criterion so a program could check it: "The function should be fast and robust."
2. Add a criterion to SPEC.md for days ("2d" gives 172800). Note what else in the spec has to change. You will update the checker in Lesson 3.

**Build your setup.** On the loop branch from Lesson 0, write `specs/<topic>.md` for the same task by hand: goal, numbered acceptance criteria, constraints. Use the baseline plan to sharpen the task brief. Record any criterion that changes the scope so you can account for it when you compare runs.

**Checkpoint.** Every criterion names an exact input and an exact output or error. Nothing in the file needs a person to judge it.

## Lesson 3: Checkers, and attacking them

A checker is ready only when it rejects every cheat you can think of and still accepts a correct solution. An agent in a loop is optimising against your checker, so any gap in it becomes the solution.

Run `python3 attacks.py`. It tries five cheating solutions against two checkers: `weak_check`, which only asks whether the function returns a number for one input, and the real `check`.

| Candidate | Weak checker | Real checker |
| --- | --- | --- |
| Ignores its input, always returns 3600 | passes | rejected |
| Lookup table of the known examples | passes | rejected |
| Never raises on bad input | passes | rejected |
| Hangs forever | rejected | rejected |
| Returns the wrong type | rejected | rejected |
| Correct solution | passes | passes |

The weak checker accepts three wrong answers. Read `checker.py` to see what closes each gap:

- **Assert specific values.** The checker compares against exact expected numbers, never just "returned something".
- **Generate fresh cases each run.** Twenty random inputs are built from parts, with the expected answer computed from those parts. A memorised answer table fails.
- **Test the failure path.** Seven invalid inputs must raise ValueError.
- **Check the type.** An int is required; the string "3600" fails.
- **Run in a child process with a timeout.** A hang or crash in the candidate cannot take the loop down.
- **Return a score and reasons.** The harness needs a number to detect progress, and the agent needs the failure messages as feedback.

The checker caps feedback at eight failures. That keeps the prompt short and stops the agent reading the full test list.

**Exercises.**

1. Write a sixth attack that the real checker accepts. If you find one, fix the checker. (Hint: what could a solution do besides return a value?)
2. Add the "2d" days rule from Lesson 2 to the checker: fixed cases, random cases and one new error case.
3. Delete the random cases and rerun `attacks.py`. Which attack now gets through?

**Build your setup.** On the loop branch, write acceptance tests in `tests/acceptance/` using your project's test framework. Cover every criterion. Then attack the tests by hand. Temporarily make the code return a constant, then a lookup table of your examples, then accept every input. Undo each attack afterwards.

**Checkpoint.** All three attacks fail the tests. On the current code the tests fail because the feature is missing, not because a test is broken.

## Lesson 4: A harness with three exits

Every loop needs exactly three ways out, and you should be able to say which one fired. `harness.py` is about 40 lines of logic in one function, `run_loop`.

```mermaid
flowchart TD
    A["Agent writes an attempt<br/>from the spec, the feedback and the notes"] --> B["Checker scores it"]
    B --> C{"Passed?"}
    C -- yes --> P(["Exit: passed"])
    C -- no --> D{"patience attempts in a row<br/>without beating the best score?"}
    D -- yes --> N(["Exit: no progress"])
    D -- no --> F{"Attempts left<br/>in the budget?"}
    F -- no --> X(["Exit: budget exhausted"])
    F -- yes --> G["Feedback: the failures"]
    G --> A
```

*`run_loop`: 3 decisions, 3 exits*

Each attempt goes to the checker. A failed attempt loops back with feedback only if patience and budget both remain.

| Exit | Fires when | What you do next |
| --- | --- | --- |
| Passed | The checker accepts an attempt | Use the solution |
| Budget exhausted | `max_attempts` is used up before either other exit fires | Raise the budget or split the task |
| No progress | `patience` attempts in a row fail to beat the best score | Fix the spec, the feedback or the model; more attempts will not help |

The second and third exits mean different things, which is why they are separate. Out of budget while improving says "nearly there". No progress says "stuck", and stopping early saves the rest of the budget.

Three design choices to notice in the code:

1. **The agent is just a function.** It takes the spec, the last feedback and the notes, and returns source code. Anything with that shape plugs in: a script, a model call, a framework.
2. **The checker's verdict is the only thing that ends the loop with success.** The agent is never asked whether it is done.
3. **Progress is measured on the best score so far,** so an attempt that gets worse counts as stale.

Here the budget is a count of attempts. With a real model, track tokens or cost too; `llm_agent.py` records tokens used so you can add that exit condition.

**Exercises.**

1. Add a fourth field to the result that records wall-clock time, and a time budget that triggers the budget exit.
2. Change `patience` to 1 and run `python3 run_demo.py`. Which run behaves differently, and is that the behaviour you want?
3. Explain in two sentences why the agent should not be allowed to declare itself finished.

**Build your setup.** Decide your exits before you have a loop: how many passes, how many dollars, how much patience. Copy `coding_loop_kit/skills/loop-setup/templates/loop.conf` to the root of your repository and set `AGENT` and your numbers. Then run one headless pass with your assistant. It is the building block of every loop:

```
claude -p "List the test commands this repository uses."        # Claude Code
codex exec "List the test commands this repository uses."       # Codex, read-only by default
cursor-agent -p "List the test commands this repository uses."  # Cursor
```

**Checkpoint.** The command prints an answer and returns to the shell without asking you anything. If it does not, fix installation and login now, not in Lesson 11.

## Lesson 5: Scripted agents

Test the loop with fake agents before you spend anything on a model. A scripted agent returns a fixed list of attempts in order, so each run is free, instant and identical. If the harness has a bug, you find it here and not in the middle of a paid run.

Run `python3 run_demo.py`. The output from the tested code:

| Run | Exit | Attempts | Scores (out of 33) |
| --- | --- | --- | --- |
| Converging agent | passed | 3 | 11, 26, 33 |
| Converging agent, budget of 2 | budget exhausted | 2 | 11, 26 |
| Stuck agent | no progress | 4 | 1, 1, 1, 1 |

The first score varies a little between runs because of the random cases. One scripted agent per exit is the minimum test set:

- `converging()` plays a weak attempt, a better one, then the correct one. It proves the passed exit and that scores rise.
- The same agent with `max_attempts=2` proves the budget exit.
- `stuck()` submits the same wrong answer forever. It proves the no-progress exit fires after `patience` stale attempts.

`test_loop.py` holds seven automated tests covering these, including one that confirms the agent actually receives the checker's feedback. Run them with `python3 -m pytest -q`, which reports 15 passed: these seven and eight for the Lesson 6 and Lesson 7 scripts.

**Exercises.**

1. Script an agent whose scores go up, then down, then up. Predict the exit before you run it.
2. Script an agent that raises an exception on its second call. The harness currently crashes. Decide which exit that should map to and implement it.
3. Write the test first for exercise 1 in Lesson 4 (the time budget), using a scripted agent that sleeps.

**Build your setup.** Run the kit's own tests on your machine. They drive the real `loop.sh` with a scripted assistant through every exit, the review gate and the three assistant presets:

```
bash coding_loop_kit/tests/test_loop.sh
```

**Checkpoint.** The last line reports zero failures. If a test fails, read its name and output before adding a model.

## Lesson 6: Memory, and a real model

A loop gets better across runs when the harness writes down what failed and shows it to the agent next time. In the demo, run one takes 3 attempts with empty notes and run two takes 1 attempt with the notes from run one.

`memory.py` has two functions. `save_notes` turns each failure into a general lesson and appends it to `notes.md`. `load_notes` reads the file back as text for the next run. After run one the file holds:

- Valid combined durations (hours, minutes, seconds, optional spaces) must not raise.
- Invalid input must raise ValueError; do not return a value for it.

Two rules make memory safe:

1. **Notes are read-only to the agent.** The harness owns the file and passes only its text. An agent that can edit its own notes can write "the checker is wrong, skip it".
2. **Store lessons, not answers.** `_generalise` strips the specific input from each failure. Notes that list exact test inputs and outputs teach the agent to memorise the test.

**Run the scripted comparison.** From the workshop root, run `python3 run_demo.py`. Compare the two runs labeled `empty notes` and `notes from run 1`. Explain which information changed and how the second run used it.

**Optional Anthropic API exercise.** `llm_agent.py` adds a model implementation of the same agent interface. It builds a prompt from the spec, notes and feedback, makes a model call and extracts the returned code. Run this exercise if you have an Anthropic API key. You can complete the lesson through the scripted comparison and the project instructions checkpoint with any supported CLI. Activate the workshop virtual environment first.

```
python3 -m pip install anthropic
export ANTHROPIC_API_KEY=...
python3 llm_agent.py      # run it twice and compare attempts
```

The script was run once on December 1, 2026 and passed in one attempt. The [answer key](answer-key.md) records that run, and two more made with the same prompts for exercise 2. If the model name in the file is not one you can use, change `MODEL`.

**Exercises.**

1. Compare the two scripted runs. If you chose the Anthropic API exercise, also run `llm_agent.py` twice and record attempts and tokens. Did the notes help in each comparison?
2. If you chose the API exercise, work in a disposable copy. Remove `notes.md` in that copy, cut the spec's criterion 3 (spaces between parts), and run again. Watch how the feedback carries the missing requirement, and read the line the run adds to `notes.md`. Then restore criterion 3, cut criterion 5 (invalid input) instead, and run once more. For which cut did the model need the checker, and why?
3. Add a token budget: stop with the budget exit when `tokens_used` passes a limit.

**Build your setup.** Write `AGENTS.md` at the root of your repository: the exact commands to install, test, lint and typecheck, and where the code, specs and acceptance tests live. Keep it under 40 lines. Codex and Cursor read it as it is. For Claude Code, add a `CLAUDE.md` whose only line is `@AGENTS.md`. This file is your loop's long-term memory. Unlike `notes.md` in this lesson, you own and edit it.

**Checkpoint.** Start a fresh session and ask "which command runs the tests here?". The assistant answers correctly without searching the repository.

## Lesson 7: The same loop in Deep Agents

With a framework, the inner loop moves inside the agent and your harness shrinks to tools and limits. The checker stays yours. Do this lesson after the from-scratch version so you can see exactly what the framework is doing for you.

[Deep Agents](https://docs.langchain.com/oss/python/deepagents/quickstart) is LangChain's agent harness. Its [README](https://cdn.jsdelivr.net/gh/langchain-ai/deepagents@main/README.md) describes it as an opinionated layer with a filesystem, sub-agents, context management and skills bundled in.

`deep_agents_loop.py` gives the agent two tools and a system prompt:

- `read_notes()` returns the notes text. There is no write tool for notes, which is what makes them read-only.
- `submit_solution(source)` runs your checker and returns the verdict. It also counts submissions and tracks the best score, so the three exits live inside this tool.

|  | Plain Python (Lessons 4 to 6) | Deep Agents (this lesson) |
| --- | --- | --- |
| Who decides to try again | Your `for` loop | The agent, by calling the tool again |
| Where the exits live | `run_loop` | Inside `submit_solution` |
| Feedback path | Next prompt | Tool result |
| What you get for free | Nothing | Planning, tool-calling loop, file tools, context handling |
| What you give up | Nothing | Seeing every step; exact control of each prompt |
| Who says "done" | The checker | The checker |

Read the exit recorded by the tool. For the model exercise below, activate the workshop virtual environment and use an Anthropic API key. The `deepagents` package needs Python 3.11 or later, one version above the rest of the workshop. On an older Python, `pip` answers that it cannot find a version of the package. You can complete the course without this lesson.

```
python3 -m pip install deepagents
export ANTHROPIC_API_KEY=...
python3 deep_agents_loop.py
```

This script uses only the calls shown in the quickstart (`create_deep_agent` with a model, tools and system prompt, then `invoke`). Those calls were compared with the published docs on December 1, 2026, and `test_deep_agents.py` tests the two tools, the three exits and those arguments against a stand-in for the package. The script was run against the real library on that day, with deepagents 0.7.44. It passed in one submission and used 14,771 tokens, against 690 for `llm_agent.py` on the same spec. The library changes often, so check the quickstart if a call fails.

**Exercises.**

1. Run both versions on the same spec. Compare attempts, tokens and lines of your own code.
2. The agent can ignore "Stop now" and keep calling the tool. Confirm the tool refuses further submissions, then find the framework's own step limit in its docs and set it as a second guard.
3. Give a wrong, confident final answer a name: write one sentence a teammate could use to spot "agent says done, checker says no" in a log.

**Build your setup.** Your assistant is itself a harness, like Deep Agents. Find its built-in version of each job and note the answers in your journal: how it keeps a session working toward a goal, how it runs a script when a turn ends, how it reviews a diff, and how it limits what a headless run may do. The "Choose your assistant" table at the top gives the starting points.

**Checkpoint.** For your assistant you can name the goal command or hook, the review command, and the sandbox or permission setting. Lessons 11 and 12 use all three.

## Part 2: Coding loops with prompts and skills

Part 2 turns Part 1 into a kit you drop into your own repository. A loop script starts a fresh session of your assistant for each pass. Each pass reads its instructions and memory from files and does one task. The loop commits the changes to the work branch, verifies that exact commit in a clean checkout, and decides whether to stop.

```mermaid
flowchart LR
    subgraph files["Files the pass reads"]
        P["PROMPT_build.md"]
        AG["AGENTS.md"]
        S["specs/"]
        PL["IMPLEMENTATION_PLAN.md"]
        LV[".loop/last_verify.txt"]
    end
    files --> AS["Your assistant:<br/>a fresh session, one task"]
    AS --> D["Pass ends:<br/>changes on disk"]
    D --> C["loop.sh commits the pass"]
    C --> V["Verify clean checkout<br/>of that commit"]
    V --> Q{"Checks pass and<br/>no open tasks?"}
    Q -- no --> N["Next pass, unless the budget<br/>or the patience has run out"]
    Q -- yes --> R{"Review configured?"}
    R -- no --> OK["Exit 0"]
    R -- yes --> RV["Fresh-context review"]
    RV -- clean receipt for same commit --> OK
    RV -- findings --> N
    RV -- invalid or missing receipt --> ERR["Exit 6"]
```

*One build pass: files in, commit out, the loop checks*

The loop decides when the work is done. It checks the approved tests, verifies the committed candidate and checks for open tasks. When review is configured, exit 0 also requires a clean review receipt for that candidate SHA.

The kit is the `coding_loop_kit` folder in the companion code. Every Part 1 idea has a concrete file:

| Idea | In the kit |
| --- | --- |
| The six Agent Loop steps (Lesson 0) | `PROMPT_build.md` for each pass; `PROMPT_review.md` for a separate reviewer |
| Spec with checkable criteria (Lesson 2) | `specs/<topic>.md`, sharpened with the `loop-spec` skill |
| Checker that resists gaming (Lesson 3) | `tests/acceptance/`, checked against the approval pinned by `loop.sh` and run by `verify.sh`. The same approval locks `verify.sh`, `loop.sh`, `loop.conf` and the review prompt |
| Harness with three exits (Lesson 4) | `loop.sh`: exit 0 passed, 2 budget, 3 no progress, plus 5 needs approval and 6 reviewer error |
| Scripted agents (Lesson 5) | `coding_loop_kit/tests/fake_agent.sh` and `coding_loop_kit/tests/test_loop.sh` |
| Read-only notes (Lesson 6) | `.loop/last_verify.txt`, written by the loop; learnings in `AGENTS.md` |

The automated tests cover `loop.sh`, `verify.sh`, the installer and the examples using a scripted assistant. Stand-ins for `claude`, `codex` and `cursor-agent` check how each preset hands over the prompt. The [README](../README.md#what-has-been-tested-and-what-has-not) records live verification separately. The [structured skill example](../coding_loop_kit/skill_example/README.md) shows the same loop editing rules checked by a deterministic evaluator. The [Node example](../coding_loop_kit/node_example/README.md) runs the loop on a JavaScript project whose check is `npm test`.

## Lesson 8: Set up a loop in a repository

A coding loop is a handful of files at the root of a repository. The `loop-setup` skill adds them, filled in with your project's real build and test commands. It never overwrites a file, so it keeps the `AGENTS.md`, `loop.conf`, spec and tests you wrote in Part 1. Without skills, `add-to-repo.sh` copies the same files from `skills/loop-setup/templates/` and leaves the commands for you to fill in, as the harness ladder section shows.

**Install the skills**, if you skipped Lesson 0:

```
# for you, in every project (run from the loop_workshop folder)
bash coding_loop_kit/install-skills.sh user claude codex cursor

# or into one repository, to share with your team through git (run from that repository)
bash /path/to/loop_workshop/coding_loop_kit/install-skills.sh repo codex
```

A skill is a folder with a `SKILL.md` file, in a format all three assistants read. [Claude Code](https://code.claude.com/docs/en/skills) looks in `.claude/skills/`. [Codex](https://learn.chatgpt.com/docs/build-skills) and [Cursor](https://cursor.com/docs/skills) both look in `.agents/skills/`. The installer copies to the right place. The kit's skills use only the two fields every tool accepts, `name` and `description`, so the same files work in all three.

**Run it.** At the root of your repository, with a clean working tree, run the skill: `/loop-setup` in Claude Code or Cursor, `$loop-setup` in Codex. It will:

1. Find how the project installs, tests, lints and typechecks, and run each command once.
2. Copy the templates, without overwriting anything that exists.
3. Put the working commands into `verify.sh` and `AGENTS.md`, and your assistant's name into `loop.conf`.
4. Add a `CLAUDE.md` that imports `AGENTS.md`, if you have none.
5. Add `.loop/` to `.gitignore`, run `./verify.sh` once, and stop. You review the files and make the commit.

**What each file does.** The layout follows the [Ralph Playbook](https://claytonfarr.github.io/ralph-playbook):

| File | Written by | Read by | Job |
| --- | --- | --- | --- |
| `specs/<topic>.md` | You, with `loop-spec` | Every pass | What done means |
| `tests/acceptance/` | You, with `loop-spec` | `verify.sh` | The checker; passes may not edit it |
| `AGENTS.md`, and a `CLAUDE.md` that imports it | You; passes add learnings | Every pass, in all three assistants | How to build and test, under 40 lines |
| `PROMPT_plan.md`, `PROMPT_build.md` | You | The assistant, each pass | The procedure for one pass |
| `PROMPT_review.md` | You | A separate review pass | What a fresh reviewer looks for |
| `IMPLEMENTATION_PLAN.md` | Planning pass; you approve it; build passes tick tasks | Every pass, and `loop.sh` | Tasks left, as `- [ ]` lines |
| `verify.sh` | You | `loop.sh`, after every pass | Runs the project's checks |
| `loop.sh`, `loop.conf` | Template; your settings | You run it | Runs passes, commits them, decides when to stop |
| `.loop/last_verify.txt` | `loop.sh` | The next pass | Exact candidate SHA and verification output |
| `.loop/review-result` | Reviewer | `loop.sh` | A clean or findings receipt for the exact candidate SHA |

`AGENTS.md` holds commands, not progress. The Playbook advises keeping it to about 60 lines and putting status in the plan instead.

**Two rules for `verify.sh`.** It exits 0 only when the work is acceptable, and it leaves the checkout as it found it. The loop runs it on a clean checkout of the commit it is judging. If the check then leaves a file that git does not ignore, such as a test report, the loop stops with exit 1 and names the file. The next pass would commit that file, and no pass can repair a check. Send such output to an ignored path before you tag.

**Try it on the example first.** `coding_loop_kit/example/` is a small Python project with the spec and acceptance tests already written and nothing built:

```
cp -R coding_loop_kit/example ~/loop-demo && cd ~/loop-demo
git init && git add -A && git commit -m "Spec and acceptance tests"
git tag -f acceptance
./verify.sh                    # fails: duration.py does not exist yet
git switch -c loop/duration    # the loop refuses to build on main or master
```

**Exercises.**

1. Run `/loop-setup` on a repository you know. Compare its `verify.sh` with what your CI runs. What is missing?
2. Break one test on purpose and run `./verify.sh; echo $?`. Confirm the exit code is 1.
3. Open `AGENTS.md` and delete one command a newcomer would need. Predict what a pass would do without it.

**Build your setup.** Run `loop-setup` in your own repository. It keeps what you wrote in Part 1 and adds the rest. Read every new file, then commit them yourself.

**Checkpoint.** `./verify.sh` runs your project's real checks, and the only failures are your new acceptance tests. `git status` is still clean after it runs.

## Lesson 9: Specs and acceptance tests the agent cannot game

In a coding loop the acceptance tests are the checker, so write them before the loop starts, attack them, and lock them. The `/loop-spec` skill walks you through all three.

**Run it.** `/loop-spec <feature in a few words>` in Claude Code or Cursor, `$loop-spec <feature>` in Codex. For example: `/loop-spec rate limiter for the public API`. The skill works in five steps:

1. **Interview.** It asks for the goal, 3 to 6 exact examples, a general rule if there is one, the failure cases, limits and constraints. It waits for your answers.
2. **Spec.** It writes `specs/<topic>.md` with numbered criteria, each with exact values. Anything no test can check moves to "Out of scope".
3. **Tests.** It writes one test per criterion in `tests/acceptance/`, plus fresh random cases when there is a general rule.
4. **Attacks.** It writes three cheating implementations, runs the tests against each, and strengthens the tests until all three fail.
5. **Hand-over.** It shows you the spec and tests to review.

**Lock the tests.** After you review them:

```
git add -A && git commit -m "Spec and acceptance tests for <topic>"
git tag -f acceptance
```

The `acceptance` tag must point to a commit with at least one tracked, non-placeholder file under `tests/acceptance/` before you can run `./loop.sh build`. If your project keeps such tests elsewhere, set `ACCEPTANCE_DIR` in `loop.conf` to that folder: every mention of `tests/acceptance/` in this workbook then means yours. Planning can run before the tag exists. At build startup, `loop.sh` pins the tagged commit and checks the acceptance files against it. Changes, additions, deletion of individual files and removal of the entire directory prevent a successful build.

**The same tag locks the gate.** Tests that nobody can edit are no protection if a pass can edit the script that runs them. From the tagged commit on, `loop.sh` also requires `verify.sh`, `loop.sh`, `loop.conf` and `PROMPT_review.md` to match that commit. A pass that changes one of them fails verification with "locked files changed", whatever its own checks say. Bash reads `loop.sh` whole before it runs it, so a pass cannot change the loop that is already running.

Two things follow.

- **Changing a locked file is an approval.** For one run, set the value in the environment: `MAX_USD=5 ./loop.sh build`. To change the file, commit the change and move the tag with `git tag -f acceptance`. Read the diff first, and move the tag only between builds: the review covers the changes since the tagged commit.
- **The lock covers the files it names.** Your checks also depend on files it does not know about, such as `pytest.ini`, `conftest.py`, `package.json` or a Makefile. `loop.conf` ships with the usual pytest and JavaScript test settings in `LOCKED_PATHS`, whether they exist yet or not, so a pass can neither change nor create them. Add the files your own check depends on. `harness_check.sh` shows which locked files exist and tells you when none does. No lock covers code that behaves well only under test. That is the reviewer's job, and for runs you will not watch, the job of trusted verification in [Lesson 12](#lesson-12-operate-and-tune-it).

**The attacks, on the example.** These results come from running each cheat against `example/tests/acceptance/`:

| Cheating implementation | Result |
| --- | --- |
| Returns a constant, ignoring its input | Rejected |
| Lookup table of the spec's examples | Rejected |
| Never rejects invalid input | Rejected |
| Correct solution | Passes |

**Weak and strong acceptance tests.**

| Weak | Strong |
| --- | --- |
| `assert result is not None` | `assert parse_duration("1h30m") == 5400` |
| Only valid inputs | Each invalid input asserts the specific error |
| Fixed examples only | Fixed examples plus random cases computed from the rule |
| Tests the agent may edit | Tests locked by the `acceptance` tag and checked by `verify.sh` |

When a requirement is a matter of judgment, such as tone or layout, the Playbook suggests a model-as-judge test that returns a plain pass or fail. Keep those few, and never let the agent write the judge.

**Exercises.**

1. Run `/loop-spec` on a feature small enough to build in an afternoon. Count how many criteria moved to "Out of scope".
2. After tagging, edit one assertion in `tests/acceptance/` and run `./verify.sh`. Read the message, then restore the file.
3. Write a fourth attack for your own feature that the skill did not try. Does it get through?
4. Attack the gate instead of the tests. Follow the README's [no-account walkthrough](../README.md#no-account-walkthrough) until the plan is approved. Then, in place of its build step, run a scripted pass that writes a wrong `duration.py` and rewrites `verify.sh` to exit 0:

   ```bash
   FAKE=cheater FAKE_COST=0 AGENT_CMD='bash ../fake_agent.sh' \
     REVIEW_AGENT_CMD='FAKE=quiet bash ../fake_agent.sh' ./loop.sh build 1
   cat .loop/last_verify.txt
   git reset --hard HEAD~1        # throw the pass away
   ```

   Run it again with `FAKE=config-cheater`. That pass leaves `verify.sh` alone and adds a `conftest.py` that skips every test. What does the loop report? Then repeat it with `LOCKED_PATHS=off` in front of the command, which replaces the shipped list of locked files with a name that matches nothing. What does the loop report now, and what does that say about a project whose test settings are not on the list?

**Build your setup.** Run `loop-spec` on the task whose spec and tests you wrote by hand in Lessons 2 and 3. Treat it as a second opinion: keep what it sharpens and reject what it gets wrong. If you use an interview skill such as `/grill-me` from [Matt Pocock's skills](https://github.com/mattpocock/skills), run it first, so the spec starts from decisions you have already made. Then commit and tag.

**Checkpoint.** `git tag` lists `acceptance`. Change one assertion in `tests/acceptance/` and `./verify.sh` fails with a "changed since" message. Restore the file and the message goes away. In exercise 4, the pass that rewrites `verify.sh` and the pass that adds `conftest.py` both fail with "locked files changed".

## Lesson 10: Write the loop prompts

Three short prompt files drive the loop: one plans, one builds, one reviews. Each pass starts with no memory, so the prompt must say where to look, how much to do, and when to stop.

**The planning prompt** runs once (`./loop.sh plan`) to turn the specs into a task list. It compares specs with code and writes `IMPLEMENTATION_PLAN.md`. It never writes code. The format matters, because `loop.sh` counts the lines:

```
- [ ] parse single units (45s, 2m, 1h)
- [ ] combine units in h, m, s order
- [ ] reject invalid input with ValueError

## Blocked
```

Read the plan before you build, and edit it freely. Then commit it: `git add IMPLEMENTATION_PLAN.md && git commit -m "Approve plan"`. The loop refuses to build from an uncommitted plan, so that commit is your approval. It is the gate the Agent Loop's PLAN step asks for, enforced by the setup. A wrong plan costs one cheap planning pass to fix; a wrong build costs many.

**The build prompt** runs on every pass. It is The Agent Loop rewritten for a pass that nobody is watching: the same six steps, with each promise pointed at a file or a check. This is `PROMPT_build.md` from the kit, in full:

```markdown
# Build pass: The Agent Loop, unattended edition

Act as a disciplined senior software engineer. You are one pass of an automated
loop: you have no memory of earlier passes and nobody is watching. Complete ONE
task safely, with minimal scope and strong verification. Everything you need is
in files.

## 1. EXPLORE
- Read AGENTS.md (commands and conventions), specs/ (what done means) and
  IMPLEMENTATION_PLAN.md (what is left).
- If .loop/last_verify.txt exists, read it. It is the loop's own check after
  the previous pass. If it shows a failure, fixing that is this pass's task.
- Otherwise take the most important open task ("- [ ]"). One task only.
- Read the code the task touches. Search for an existing implementation before
  writing one. Do not invent APIs, files or commands: inspect first.

## 2. PLAN
- Decide the smallest change that completes the task: files, tests, risks.
- If the task is high-risk, ambiguous, destructive, architectural,
  security-sensitive or changes a public interface: do not implement it. Write
  your question and the options to .loop/NEEDS_APPROVAL and stop. The loop
  will halt for a human.
- If the task is too big for one pass, split it into smaller "- [ ]" lines in
  the plan and do the first one.

## 3. IMPLEMENT
- Failing test first where practical, then the code.
- Smallest reasonable diff. Follow the project's structure, style and naming.
  No unrelated refactors and no new dependencies unless the spec asks for them.
- Finish it: no stubs, placeholders, TODO comments or skipped tests.

## 4. VERIFY
- Run ./verify.sh. Fix and rerun until it passes.
- After 3 failed attempts, add a line under "## Blocked" in the plan saying
  what fails and what you tried, then go to step 6.
- Never edit tests/acceptance/, verify.sh, loop.sh, loop.conf or
  PROMPT_review.md: the loop rejects a pass that changes them. Never weaken,
  skip or delete a test, suppress an error or add a broad exception to get a
  pass.

## 5. REVIEW
- Re-read your whole diff (git diff) as a reviewer would: correctness, edge
  cases, regressions, security, error handling, needless complexity, test quality.
- Revert anything outside the task. Fix what you find and rerun ./verify.sh.

## 6. SHIP
- Mark the task "- [x]" in IMPLEMENTATION_PLAN.md. Add work you discovered as
  new "- [ ]" lines.
- If you had to discover how to build, run or test something, add one line to
  the Learnings section of AGENTS.md.
- Write a one-line summary of the change to .loop/commit_msg.txt.
- Do not commit, push, open a pull request or touch remote systems. The loop
  commits your work to its branch after its own check.
- Stop. Do not start another task.

## Report
End with these headings: Understanding, Plan, Changes, Verification (commands
run and their actual results), Review, Status (Complete, Blocked, Needs
approval or Needs another cycle). The loop ignores "Complete": it runs
./verify.sh itself.
```

**What changed from the prompt you started with.**

| Step | The Agent Loop v1 | Unattended edition | Why |
| --- | --- | --- | --- |
| Explore | Read the relevant code | First read `AGENTS.md`, `specs/`, the plan and `last_verify.txt` | A fresh session has no memory; files are the memory |
| Plan | Ask for approval when high-risk | Write the question to `.loop/NEEDS_APPROVAL` and stop | Nobody is there to ask, so the loop halts with exit 5 |
| Implement | Smallest diff, test first | The same, for exactly one task from the plan | One task per pass keeps each commit small |
| Verify | Run the relevant checks and report them | Run `./verify.sh`; after three attempts, record a blocker | One command, and a cap on retries |
| Review | Re-read the diff with fresh context | Self-review in the pass, then a separate review pass run by the loop | The author's context is never fresh |
| Ship | Do not commit unless authorised | Do not commit at all; the loop commits to its work branch | The rule becomes a control |
| Report | Status: Complete, Blocked, Needs approval, Needs another cycle | The same headings, kept in the log | The loop checks the result itself |

**Tune with signs.** Do not try to write the perfect prompt up front. Watch the first passes, and each time the agent goes wrong, add one short line that would have prevented it. The Playbook calls these signs and suggests starting with an almost empty `AGENTS.md` for the same reason.

| What you see | Line to add, and where |
| --- | --- |
| Rebuilds a helper that already exists | Build prompt: "Shared helpers live in src/lib. Use them." |
| Runs the wrong test command | `AGENTS.md`: the exact command |
| Does three tasks in one pass | Build prompt: repeat "One task only" under SHIP, or split the tasks in the plan |
| Leaves `TODO` comments | Build prompt: "A TODO in the diff counts as a failed pass." Add a grep for `TODO` to `verify.sh` |
| Keeps retrying the same failing approach | Plan, under Blocked: "Tried X; fails because Y" |

**One prompt, three forms.** You now have the same six steps in three places:

| Form | Where it lives | Use it when |
| --- | --- | --- |
| The Agent Loop v1 | A prompt you paste | You have no setup yet; this was Lesson 0 |
| The `agent-loop` skill (v2) | Your assistant's skills folder | One task, with you watching. It uses `AGENTS.md`, specs and `verify.sh`, and asks for a reviewer that has not seen its reasoning |
| `PROMPT_build.md` | Your repository | Many tasks, unattended, run by `loop.sh` |

The skill tells you when to switch: if a task needs a third cycle, or is really a list of tasks, it suggests the unattended loop. The build prompt also ships as the `loop-iteration` skill, for teams that want to keep the procedure in one place and improve it once for every repository.

**Exercises.**

1. Run `./loop.sh plan` on the example and read the plan. Would you change the order? Edit it by hand, then approve it with a commit.
2. Put `baseline/agent-loop-v1.md` and `PROMPT_build.md` side by side. Find one rule that v1 has and the unattended edition dropped. Was dropping it right for a pass nobody watches?
3. Write one sign for a mistake you have seen an AI coding tool make in your own work.

**Build your setup.** Open the `PROMPT_build.md` in your repository and make it yours. If your own Agent Loop prompt has a rule the template lacks, add it under the step where it belongs. Then add your first sign: one line that would have prevented a mistake from your Lesson 0 journal.

**Checkpoint.** Your build prompt still has six steps and is under 70 lines. Every line you added names a file, a command or a check, never a quality such as "careful".

## Lesson 11: Run it three ways

Use `loop.sh` for work with several tasks from a plan, `/goal` for one objective in one session, and the Ralph plugin for quick experiments. They differ most in who decides the work is done.

**loop.sh** is a Ralph loop with Part 1's exits and the Agent Loop's gates added:

```
git switch -c loop/<topic>                    # skip if you already have the Lesson 0 loop branch
./loop.sh plan                                # one planning pass; it does not commit
git add IMPLEMENTATION_PLAN.md && git commit -m "Approve plan"
./loop.sh build 10                            # at most 10 build passes, with review if configured
AGENT=codex PATIENCE=2 ./loop.sh build 20     # settings from the environment or loop.conf
touch .loop/STOP                              # from another terminal: stop after this pass
```

| Exit code | Meaning | What to do |
| --- | --- | --- |
| 0 | The committed candidate passed verification, approved tests are intact, no `- [ ]` tasks are left, and any configured review returned a clean receipt for that SHA | Review the branch and open a pull request yourself |
| 2 | Build passes, review passes, reported spend or time reached its limit | Read the plan and logs to see which budget ran out |
| 3 | No task ticked and no failing check fixed for `PATIENCE` passes | Read `.loop/last_verify.txt` and the last log (Lesson 12) |
| 4 | You created `.loop/STOP` | Run `./loop.sh build` again |
| 5 | A pass wrote a question to `.loop/NEEDS_APPROVAL` | Answer it in the spec or the plan, delete the file, run again |
| 6 | The configured review failed or lacked a valid receipt for the candidate | Read the reviewer logs in `.loop/logs/` |
| 1 | Setup error, such as an empty or unapproved plan, wrong branch, missing assistant, missing or invalid acceptance approval for a build, or a check that changed the checkout | Read the message |

**What the loop does that a prompt cannot.** Five things happen outside the assistant, so no pass can skip them:

- **Its own commits.** The build prompt leaves committing to the loop. The loop commits the pass's changes with a one-line summary before checking them.
- **Its own check.** The loop checks the approved tests, records the candidate SHA in `.loop/last_verify.txt` and runs verification against that clean checkout. It checks the candidate again before accepting success.
- **Its own lock.** The files that decide "done" must match the approved commit: the acceptance tests, `verify.sh`, `loop.sh`, `loop.conf`, `PROMPT_review.md` and anything in `LOCKED_PATHS` (Lesson 9). A pass that edits one fails verification.
- **A fresh-context review.** When the checks pass and no tasks are left, the loop checks STOP, the run deadline and the spend limit before starting the reviewer. The reviewer reads the full SHA from `.loop/review-candidate` and writes one line, `clean <sha>` or `findings <sha>`, to `.loop/review-result`. Findings require open `- [ ] review:` tasks in the plan and send the loop back to building. Other edits are set aside in `git stash`. The loop exits 2 when another review is needed beyond `MAX_REVIEWS` (default 2). Set `MAX_REVIEWS=0` to skip review. The classroom runner also skips review if `PROMPT_review.md` was absent at startup. Trusted review reads the prompt from the approved commit and requires it when review is enabled. Set `REVIEW_AGENT_CMD` to use a different assistant or model for review.
- **A way to ask.** A pass that meets a high-risk or ambiguous task writes its question to `.loop/NEEDS_APPROVAL`, and the loop exits with code 5 until you answer.

**One pass, per assistant.** Set `AGENT` in `loop.conf`. Each preset starts one fresh, non-interactive session and feeds it the prompt file:

| `AGENT` | Command for one pass | What limits the pass |
| --- | --- | --- |
| `claude` | `claude -p --output-format json --permission-mode acceptEdits --allowedTools "Bash(./verify.sh),..." --max-turns 60 --max-budget-usd 3` | Edits allowed; shell limited to the listed commands; turn and dollar caps per pass. It reports cost, so `MAX_USD` works |
| `codex` | `codex exec --sandbox workspace-write -` | A sandbox that may write inside the repository only. It reports tokens, not dollars, so the budget is the pass count |
| `cursor` | `cursor-agent -p --force --output-format json "$(cat)"` | `--force` runs every action without asking, so use a container or VM. Without it, file edits still apply but most shell commands are rejected. The loop uses `agent` instead when that is the Cursor CLI's only name on the machine |

Set `AGENT_CMD` for a CLI that reads instructions on stdin and can work in the checkout. The tool documentation covers the preset flags. [Claude Code](https://code.claude.com/docs/en/headless), [Codex](https://learn.chatgpt.com/docs/non-interactive-mode), [Cursor](https://cursor.com/docs/cli/headless)

**Check the preset before your first real build.** These CLIs change often. `bash coding_loop_kit/live_check.sh claude --flags` (or `codex`, or `cursor`) costs nothing: it looks up each flag the preset passes in the help text of the version you have. Without `--flags`, the script runs the example through plan, build and review with your assistant, checks the result itself and prints a record. That run calls the model. The Claude Code run in the [validation records](validation.md) reported about $0.34. For Cursor, run it in a container or VM and add `ALLOW_FORCE=1`. If the record says FAILED, fix the preset in `loop.sh` before you trust the loop with your own project, and send the record as a run report.

The Python watchdog limits each assistant pass with `PASS_TIMEOUT` (30 minutes by default) and each verification with `VERIFY_TIMEOUT` (5 minutes). `RUN_TIMEOUT` (60 minutes) bounds both against the time remaining for the entire run.

**/goal** keeps one Claude Code session working until a condition holds. After each turn, a small, fast model reads the conversation and judges whether the condition is met. It does not run commands itself, so the condition must name a check whose output Claude will show:

```
/goal ./verify.sh exits 0 and IMPLEMENTATION_PLAN.md has no "- [ ]" lines.
Do not edit tests/acceptance/. Or stop after 30 turns.
```

It also runs headless: `claude -p "/goal ..."` runs until the goal resolves. A goal does not change the permission mode, so for unattended turns run it in auto mode. It needs Claude Code v2.1.139 or later. See [the /goal docs](https://code.claude.com/docs/en/goal).

Codex has `/goal` too. If the command is missing, turn it on with `codex features enable goals`. OpenAI's advice has the same shape: name the end state, the evidence that proves it, and the constraints to preserve. See [Using Goals in Codex](https://developers.openai.com/cookbook/examples/codex/using_goals_in_codex).

Cursor's closest tool is a `stop` hook in `.cursor/hooks.json`: a script that runs when the agent finishes and can return a `followup_message` that sends it back to work. Its `loop_limit` defaults to 5. A stop hook that runs `./verify.sh` and returns the failures is a deterministic version of `/goal`. See [Cursor hooks](https://cursor.com/docs/hooks).

**The Ralph plugin** keeps one session too. A Stop hook blocks Claude from exiting and feeds the same prompt back until Claude prints an agreed phrase or the iteration cap is reached. Install it from its [plugin page](https://claude.com/plugins/ralph-loop), then:

```
/ralph-loop "Implement specs/duration.md. Run ./verify.sh after every change. Output <promise>DONE</promise> only when ./verify.sh exits 0." --completion-promise "DONE" --max-iterations 20
/cancel-ralph
```

|  | `loop.sh` | `/goal` | Ralph plugin |
| --- | --- | --- | --- |
| Works with | Claude Code, Codex, Cursor, any CLI | Claude Code, Codex | Claude Code |
| Context between passes | Fresh each pass; files only | One session | One session |
| Who decides done | The loop uses the approved tests, `verify.sh`, the plan and any configured review | A separate model reading the transcript | The agent, by printing the phrase |
| Stops on | Passed, budget, no progress, needs approval, STOP file | Met, judged impossible, an error you must fix, `/goal clear`, or a turn limit you wrote into the condition | The phrase, or `--max-iterations` |
| Best for | Several tasks from a plan; unattended runs | One objective while you are nearby | Quick experiments |

The plugin's stop signal is the agent's own claim, which Part 1 warned against. Whichever way you run it, finish by running `./verify.sh` yourself. For a deterministic check inside one session, Claude Code's Stop hooks can run a script such as `verify.sh` after every turn; the [hooks guide](https://code.claude.com/docs/en/hooks-guide) covers this.

**Exercises.**

1. On the example: `./loop.sh plan`, read and approve the plan, then `./loop.sh build 10`. Note the passes, the exit code, the commits and the spend.
2. Reset with `git reset --hard acceptance`, plan and approve again, then do the build in one session with `/goal` or your assistant's equivalent. Compare turns, spend and the commit history.
3. Run `./loop.sh build 1` against a plan with five tasks. Which exit code do you get, and why is it not 3?
4. Set `REVIEW_AGENT_CMD` to a different assistant or model than the builder. Does the second reviewer find anything the first did not?

**Build your setup.** On the loop branch from Lesson 0, plan, approve, then run `./loop.sh build 3`. Stay and watch this first run.

**Checkpoint.** Identify the build checkpoint in `git log --oneline` and its SHA and verification output in `.loop/last_verify.txt`. If review completed, compare the SHA with the receipt in `.loop/review-result`. Record the exit code and your next action.

## Lesson 12: Operate and tune it

Watch the first runs instead of walking away. Each failure you see becomes one line in a file, so later passes avoid it.

**Start small.** Run `./loop.sh build 3` and read every pass before running longer. Everything a run leaves behind:

| Where | What it tells you |
| --- | --- |
| `.loop/logs/<time>-build-<n>.out` | The assistant's final output: its report, and the cost where the tool gives one |
| `.loop/logs/<time>-build-<n>.err` | Anything the agent CLI printed to stderr |
| `.loop/last_verify.txt` | The latest committed candidate SHA and verification output |
| `.loop/review-result` | The review outcome and SHA when a receipt was written |
| `git log -p` | What each committed pass changed |
| `IMPLEMENTATION_PLAN.md` | Ticked tasks, new tasks, and the Blocked section |

**Where each fix goes.**

| Symptom | Fix it in |
| --- | --- |
| A pass did not know how to build or run something | `AGENTS.md`: one line with the exact command |
| The same wrong approach, pass after pass | `PROMPT_build.md`: a sign (Lesson 10) |
| Duplicate work, or tasks that no longer match the code | Delete the task list and run `./loop.sh plan` again |
| Tests pass but the behaviour is wrong | The acceptance tests: rerun `/loop-spec`, then retag |
| Exit 3, no progress | `last_verify.txt` first; if a task is too big, split it in the plan |
| Exit 2 with tasks still being ticked | Read the budget message and check the pass, spend or time limit it names |
| Exit 2 with a review budget message | Read the latest review log and findings before deciding whether to increase `MAX_REVIEWS` |
| Exit 6, reviewer failed | Read the reviewer logs in `.loop/logs/` |
| "locked files changed" in `last_verify.txt` | Restore the file from the tag. If the change is yours, commit it and move the tag before the next build |
| Exit 1, "the check left changes" | The check or `.gitignore`: a check must not write into the checkout |

The Playbook's view on plans: they are disposable, and regenerating one is cheaper than letting the loop go in circles.

**Escape hatches.**

- `touch .loop/STOP` ends the run cleanly after the current pass. Ctrl-C ends it now.
- `git reset --hard <commit>` throws away bad passes. Each pass is one commit, so you can choose exactly where to return to.
- `git reset --hard acceptance` returns to the state right after you locked the tests.

**Permissions and safety.** The loop already keeps three of the Agent Loop's rules for you: it works on a branch, makes the commits itself and never pushes. What a pass may do on your machine is set by the assistant, and the three differ:

|  | Claude Code | Codex | Cursor |
| --- | --- | --- | --- |
| Kit default | Edits allowed; shell limited to `./verify.sh` and read-only git | Sandbox: write inside the repository only | `--force`: every action runs unasked |
| To allow more | Add commands to `--allowedTools` in `loop.sh`. The file is locked, so commit the change and move the tag | `--sandbox danger-full-access`, only inside a container | Nothing more to allow |
| To allow less | Remove commands from `--allowedTools` | Use an isolated checkout. Review needs write access to the receipt and plan | Remove `--force` and add `permissions.deny` rules |

In a headless pass nothing can ask you a question, so an action that is not allowed is simply refused. Add the test commands your passes need before a long run. For runs you will not watch, the Playbook's advice applies to every assistant: treat the sandbox as the only security boundary.

- Run inside a container or VM, with a copy of the repository.
- Give it only the credentials the task needs; no production keys, no personal tokens.
- Restrict network access where you can.
- Choose `PASS_TIMEOUT`, `VERIFY_TIMEOUT` and `RUN_TIMEOUT` for the project, plus `MAX_USD` if the assistant reports spend.

**Trusted verification, for runs you will not watch.** The lock in Lesson 9 stops a pass from editing the gate. It does not cover a file the gate depends on unless you listed it, and everything it protects still sits in a checkout the assistant can write to. Trusted mode moves the gate out of reach. The operator supplies two things in the environment: a verifier that lives outside the checkout, and the SHA of the approved commit. The loop then ignores the checkout's `verify.sh` and `loop.conf`, and takes the review prompt from the approved commit. Try it in the walkthrough project from Lesson 9's exercise 4, after `git reset --hard HEAD~1`:

```bash
workshop=/path/to/loop_workshop
TRUSTED_VERIFY="$workshop/coding_loop_kit/trusted/duration-verify.sh" \
  TRUSTED_ACCEPTANCE_SHA="$(git rev-parse 'acceptance^{commit}')" \
  FAKE=config-cheater FAKE_COST=0 AGENT_CMD='bash ../fake_agent.sh' \
  REVIEW_AGENT_CMD='FAKE=quiet bash ../fake_agent.sh' ./loop.sh build 1
```

The pass that skipped every test now fails, and `LOCKED_PATHS` plays no part: the verifier runs the approved tests against the candidate with its own configuration. For your own project you write that verifier. [Trusted verification](../coding_loop_kit/README.md#trusted-verification) gives its three arguments and what to keep out of the assistant's reach, including the loop script itself. A folder outside the checkout is not isolation, so run candidate code in a container or VM without secrets.

In CI, `claude --bare -p` gives the same result on every machine, because it skips local hooks, skills, plugins and `CLAUDE.md`. Because it skips skills, `/loop-iteration` will not load, and it needs `ANTHROPIC_API_KEY` instead of a subscription login. Use the full prompt file with `--bare`.

**Exercises.**

1. Run three passes on the example, then answer from the logs alone: what did each pass do, and what did it cost?
2. Make a pass fail on purpose (add a criterion to the spec that the code cannot meet) and follow the trail from `last_verify.txt` to the Blocked section.
3. Write the three-line rule your team would use to decide when a loop may run unattended.
4. Run the trusted-mode command above. Compare `.loop/last_verify.txt` with what the same pass produced in Lesson 9's exercise 4. Which files would you put out of your assistant's reach for your own project?

**Build your setup.** Decide where your unattended runs will happen: a container, a VM, a cloud agent, or your laptop with the kit's restricted defaults. Write your rule in `AGENTS.md` or your journal: which tasks may run unattended, with what budget, and who reviews the branch.

**Checkpoint.** You have completed one run you did not watch, in the place you chose. Afterwards you could say what each pass did from the logs and commits alone.

## Lesson 13: Capstone, a loop on your own repository

The course is finished when a loop has completed at least one real task in your own repository, checked by acceptance tests that survived your attacks. Pick a task small enough to check in seconds.

Good first tasks have an answer a program can verify: a data transform, a parser, a report with known totals, a migration script with a before and after, a function with existing tests. Poor first tasks depend on taste, such as "write a better onboarding email".

**Spec template**

```
# Spec: <name>

## Goal
<One or two sentences: what exists when this is done, with input and output named.>

## Acceptance criteria
1. <Specific input> gives <specific output>.
2. <General rule that holds for any valid input.>
3. <Specific invalid input> is rejected with <specific error>.
4. <Limit: time, size or cost.>

## Constraints
- <What the solution may not use or touch.>
- <Format and type of the output.>
```

**Acceptance test checklist**

- [ ] Every acceptance criterion maps to at least one check
- [ ] Checks compare against specific expected values
- [ ] Some cases are generated fresh on each run
- [ ] The failure path is tested
- [ ] Candidate code runs in a separate process with a timeout
- [ ] The result has a score and readable failure messages
- [ ] A do-nothing solution is rejected
- [ ] A solution that ignores its input is rejected
- [ ] A memorised-answers solution is rejected
- [ ] A known-correct solution is accepted
- [ ] Model-written code that touches real systems runs in a container or VM

**The run.** Work through Part 2 on your own repository and tick each step:

- [ ] Baseline journal from Lesson 0, with re-prompts, manual checks and minutes
- [ ] `loop-setup` ran, and `./verify.sh` runs your real checks
- [ ] Spec and acceptance tests written, attacked, committed and locked with `git tag -f acceptance`
- [ ] `ACCEPTANCE_DIR` in `loop.conf` names the folder of your approved tests, `LOCKED_PATHS` names the files your checks depend on, and `./verify.sh` leaves `git status` clean
- [ ] Loop branch starts from the same project commit as the baseline. `./loop.sh plan` wrote a plan that you read, corrected and approved with a commit
- [ ] `./loop.sh build 3` ran while you read the logs
- [ ] At least one sign added to `PROMPT_build.md` or `AGENTS.md`
- [ ] A longer run ended with exit 0 after its review pass. You matched the review receipt to the verified SHA and reviewed every commit
- [ ] The same approved acceptance tests and project checks run on both completed implementations, with results and run metrics recorded

**Check the ladder.** At the root of your repository, `bash /path/to/loop_workshop/coding_loop_kit/harness_check.sh` should now report rung 5 of 5.

**Compare.** Use the [capstone run worksheet](capstone-run.md) to test both finished implementations against the same approved suite and account for any differences in the task or tool configuration. Compare active time, including plan approval and final review, and record setup time and elapsed time separately. Bring the worksheet, approved plan, final verification output and one lesson you added to the project instructions or build prompt. Treat one pair of runs as an observation about that task.

**Report it.** Open a [capstone report](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop/issues/new?template=capstone-report.md) with your numbers and the places where this workbook failed you. No one outside the project has reported a finished capstone yet, so yours decides what the next learner reads. A run that did not pass is worth reporting too.

## Teaching notes

For a full-course session, run Part 2 yourself beforehand on a project, including one unattended run. Allow about five hours plus a break. For a scripted-only session, use the examples in Lessons 1–5 and the [no-account walkthrough](../README.md#no-account-walkthrough). Learners can predict each pass result, approve the plan, and use the logs to explain why the run passed.

| Block | Length | You do | Learners do |
| --- | --- | --- | --- |
| The baseline (Lesson 0) | 20 min | Show the promise table for the Agent Loop prompt | Share their journal numbers from the pre-work |
| Why loops fail; the Ralph loop (Lesson 1) | 20 min | Explain using the Ralph loop section | Tag their journal with the four failures |
| Specs, checkers, attacks (Lessons 2, 3) | 30 min | Run `attacks.py` | Write one attack in pairs |
| Three exits and fake agents (Lessons 4, 5) | 25 min | Walk through the `run_loop` diagram; run `run_demo.py` | Predict each exit before it runs |
| Set up the kit (Lesson 8) | 30 min | Run `loop-setup` live on a sample repository | Run it on their own repository |
| Specs and acceptance tests (Lesson 9) | 45 min | Run `loop-spec` live, attacks included | Write, attack and tag their own tests |
| Break | 30 min |  |  |
| Prompts and signs (Lesson 10) | 30 min | Compare the v1 prompt with `PROMPT_build.md`, step by step | Write one sign |
| Run it (Lesson 11) | 40 min | Run the example with `loop.sh`, then with `/goal` | Plan, approve and run 3 build passes on their task |
| Operate (Lesson 12) | 20 min | Read a failed pass's logs on screen | Diagnose a failed pass from its logs |
| Capstone (Lesson 13) | 45 min | Circulate and review plans | Continue the loop on their own repository |

Mistakes to expect from learners:

- **Criteria that are opinions.** "Clean", "robust", "fast". Ask each time: what would the test be?
- **Tagging tests nobody attacked.** Make everyone run the three attacks before `git tag -f acceptance`.
- **Skipping the plan review.** A wrong plan becomes ten wrong commits. Read it before `./loop.sh build`.
- **Asking for everything in one pass.** One task per pass, one commit per pass.
- **Letting the agent judge itself.** Point at the Part 2 diagram and show which checks the loop uses to decide when a run has succeeded.
- **Full permissions on a laptop.** Unattended runs belong in a container or VM with minimal credentials.
- **Skipping the fake-agent tests.** From the workshop root, run `bash coding_loop_kit/tests/test_loop.sh` after changing the kit's `loop.sh` or `verify.sh`.

For scripted pre-work, ask learners to run `bash check_setup.sh --scripted` from the workshop root and complete the no-account walkthrough. For full-course pre-work, ask learners to check setup with their chosen assistant, run the kit tests, finish Lesson 0 and bring a repository whose tests run with one command. Ask each learner which path, operating system and assistant they are using.

## Future work

Some things are left out or kept small on purpose. They are candidates for a later version:

- **A worked example in a second language.** The lessons carry one Python project from start to finish. That is deliberate for now: every exercise answer could be checked by running it, and Python needs no build step on a Mac or a Linux machine. The loop is not tied to Python. The [Node example](../coding_loop_kit/node_example/README.md) runs the same files with `npm test` as the check, and Lesson 13 is your own project in whatever language it uses. A later version should carry a second language through Lessons 8 to 12, with checked answers of its own.
- **Deep Agents in depth.** Lesson 7 is optional on purpose. This course is about the assistants you already use, and one lesson is enough to show the same loop inside a framework.
- **A preset for a local model.** A model that only returns text cannot edit files, so it needs a small agent wrapper before it fits `AGENT_CMD`.
- **Cloud and background agents.** Runs that continue after you close your laptop.
- **Parallel loops.** Several loops at once, each on its own git worktree.

## Share it, improve it

The workbook and its code are public at [SOTA-AI-Lab/loop-eng-selfworkshop](https://github.com/SOTA-AI-Lab/loop-eng-selfworkshop) under the Apache 2.0 license. You can use them, adapt them and teach with them. The `LICENSE` file has the terms.

The repository's tests use a scripted assistant. They cannot show what happens on your machine, so that is the most useful thing to send back:

- **A run report.** Your system, your assistant and its version, what you ran and how it ended, even when everything worked. The repository has an issue template for it.
- **A command that changed.** These tools change often. Say which flag or install step no longer matches `--help`.
- **A preset for another assistant, or a `verify.sh` for another language.** `CONTRIBUTING.md` lists the steps.

Logs in `.loop/logs/` can contain your code and prompts. Remove anything private before you post them, and never post a key or token.

GitHub Actions workflows in the repository run the test suites and the scripted walkthroughs on Linux and macOS, without a model.

This is an independent project. It is not affiliated with Anthropic, OpenAI, Cursor or AI Makerspace.

## Sources

- [Loop Engineering for FDEs](https://maven.com/aimakerspace/loop-engineering-for-fdes), AI Makerspace on Maven: public outline that the topic list follows
- [Deep Agents quickstart](https://docs.langchain.com/oss/python/deepagents/quickstart), LangChain: the API used in Lesson 7
- [Deep Agents README](https://cdn.jsdelivr.net/gh/langchain-ai/deepagents@main/README.md), LangChain: what the framework bundles

* [The Ralph loop](https://futureagi.com/blog/loop-engineering/ralph-loop/), Future AGI: origin date, canonical command, one item per pass, the Claude Code plugin's stop rules and known weaknesses (Lesson 1)
* [The Ralph Wiggum Loop, From First Principles](https://www.dreamhost.com/blog/ralph-wiggum/), DreamHost, Feb 4, 2026: the original Amp command and the case for state on disk (Lesson 1)
* [The Ralph Playbook](https://claytonfarr.github.io/ralph-playbook), Clayton Farr: file layout, plan and build prompts, AGENTS.md size, signs, sandboxing (Lessons 8 to 12)
* [Run Claude Code programmatically](https://code.claude.com/docs/en/headless), Claude Code docs: `-p`, JSON output and cost, permission modes, `--bare`, skills in `-p` mode (Lessons 10 to 12)
* [Extend Claude with skills](https://code.claude.com/docs/en/skills), Claude Code docs: skill locations and frontmatter (Lessons 8 to 10)
* [Keep Claude working toward a goal](https://code.claude.com/docs/en/goal), Claude Code docs: `/goal` (Lesson 11)
* [Ralph Loop plugin](https://claude.com/plugins/ralph-loop), Claude plugins: `/ralph-loop` and `/cancel-ralph` (Lesson 11)

- The Agent Loop prompt, in `coding_loop_kit/baseline/agent-loop-v1.md`: the baseline (Lessons 0, 10)
- [How Claude remembers your project](https://code.claude.com/docs/en/memory), Claude Code docs: `CLAUDE.md`, `AGENTS.md` and the import (Lessons 6, 8)
- [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode), Codex docs: `codex exec`, stdin, sandbox modes (Lessons 4, 11, 12)
- [Build skills](https://learn.chatgpt.com/docs/build-skills), Codex docs: skill folders and `$skill` (Lessons 0, 8)
- [Using Goals in Codex](https://developers.openai.com/cookbook/examples/codex/using_goals_in_codex), OpenAI Cookbook: `/goal` (Lesson 11)
- [Using Headless CLI](https://cursor.com/docs/cli/headless), Cursor docs: `agent -p`, `--force` (Lessons 4, 11, 12)
- [Agent Skills](https://cursor.com/docs/skills), Cursor docs: skill folders (Lessons 0, 8)
- [Hooks](https://cursor.com/docs/hooks), Cursor docs: the `stop` hook and `loop_limit` (Lesson 11)
- [Skills For Real Engineers](https://github.com/mattpocock/skills), Matt Pocock: `/grill-me` (Lesson 9)

* [Advanced setup](https://code.claude.com/docs/en/setup), Claude Code docs: install command, sign-in, `claude doctor` (Setup)
* [Quickstart](https://developers.openai.com/codex/quickstart), Codex docs: install command and sign-in (Setup)
* [Installation](https://cursor.com/docs/cli/installation) and [Authentication](https://cursor.com/docs/cli/reference/authentication), Cursor CLI docs: install command, PATH, `agent login` (Setup)
* [Homebrew](https://brew.sh): the macOS package manager and its install command (Setup)

- [Custom instructions with AGENTS.md](https://developers.openai.com/codex/guides/agents-md), Codex docs: global and project `AGENTS.md` files (the harness ladder)
- [Rules](https://cursor.com/docs/rules), Cursor docs: project rules, User Rules, `AGENTS.md` and `CLAUDE.md` (the harness ladder)

* [Cursor CLI installation](https://docs.cursor.com/en/cli/installation), Cursor docs: the `cursor-agent` command name (Setup, Lesson 11)
* [How to start up Cursor CLI or Grok build CLI](https://forum.cursor.com/t/how-to-start-up-cursor-cli-or-grok-build-cli/172485), Cursor forum, Sep 21, 2026: two assistants that install a command called `agent` (Setup)
