# Contributing

Thanks for helping. This project teaches people to build a loop around an AI
coding assistant, so the most useful contributions are the ones that show
where the lessons or the kit differ from what a real machine does.

## What helps most

1. **Run reports.** The tests here use a scripted assistant. If you ran the
   loop with Claude Code, Codex, Cursor or another tool, open an issue with the
   "Run report" template, even when everything worked.
   `bash coding_loop_kit/live_check.sh <assistant>` runs the example through
   your assistant and prints the record to paste. If you finished
   Lesson 13 on your own repository, use the "Capstone report" template.
2. **Fixes to flags and install steps.** These tools change often. If a
   command in the workbook no longer matches `--help`, say which one.
3. **Presets for other assistants.** See below.
4. **`verify.sh` examples for other languages**, for
   `coding_loop_kit/skills/loop-setup/templates/`.
5. **Corrections to lessons and answers.** Edit `docs/workbook.md` or
   `docs/answer-key.md`. These files are the source.

## Before you open a pull request

Run all four test suites from the repository root. None of them calls a model.

    python3 -m pytest -q                         # 13 passed
    python3 -m pytest -q answers/                # 8 passed
    bash coding_loop_kit/tests/test_loop.sh      # 66 passed, 0 failed
    bash coding_loop_kit/tests/test_tools.sh     # 35 passed, 0 failed

If you change what the loop does, add a test for it in
`coding_loop_kit/tests/test_loop.sh`. `coding_loop_kit/tests/fake_agent.sh`
plays the assistant. Add a new behaviour there when you need one.

## Adding a preset for another assistant

A preset is one line in `preset()` in
`coding_loop_kit/skills/loop-setup/templates/loop.sh`. The command must:

- read the prompt on standard input (wrap a tool that takes an argument as
  `yourtool "$(cat)"`, the way the `cursor` preset does),
- run without asking questions, edit files in the current folder, and exit,
- start a fresh session each time.

Then:

1. Copy the changed `loop.sh` to `coding_loop_kit/example/loop.sh`. The two
   files must stay identical.
2. Add a stub-binary test next to the existing three in `coding_loop_kit/tests/test_loop.sh`.
   Tests must never reach a real assistant: put the stub first on `PATH`, or use the
   restricted `PATH` that the Cursor detection tests build.
3. Add a row to the "Assistants" table in `coding_loop_kit/README.md`, with a
   link to the tool's documentation for the flags you used.
4. Say in the pull request whether you ran it for real, and on which system.

## Conventions

- Shell scripts run on macOS's bash 3.2 and on Linux. No GNU-only flags
  (`sed -i`, `readlink -f`), and no assumption that `timeout` exists.
- Under `set -o pipefail`, do not end a pipeline with `grep -q` or `head`: the
  command before it can be killed by SIGPIPE and fail the whole line. Send
  `grep` to `/dev/null` instead.
- Part 1 uses the Python standard library only, Python 3.10 or later.
- Skills keep to `name` and `description` in their frontmatter, so one file
  works in Claude Code, Codex and Cursor.
- State what you tested and what you did not. The workbook does the same.

## Reporting a problem

Include your operating system, the output of `bash check_setup.sh` (add
`--scripted` for the no-account walkthrough), the command you ran and the
last lines it printed. Files in `.loop/logs/` help,
but they can contain your code and prompts: remove anything private first.
Never post API keys or tokens.

## License

By contributing you agree that your contribution is licensed under the
Apache License 2.0, the license of this repository.
