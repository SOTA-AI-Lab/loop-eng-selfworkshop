---
name: Run report
about: Tell us what happened when you ran the loop with a real assistant
title: "Run report: <assistant> on <macOS or Linux>"
labels: run-report
---

The maintainers' tests use a scripted assistant, so reports from real runs are
the most useful thing you can send. Remove anything private before posting:
logs can contain your code and your prompts.

**Machine**

- Operating system and version:
- Assistant and version (`claude --version`, `codex --version` or `agent --version`):
- Output of `bash check_setup.sh`:

**What you ran**

<!-- For example: ./loop.sh plan, then ./loop.sh build 5, on the example project -->

**What happened**

- Exit code and the last lines the loop printed:
- Number of passes, and cost if your assistant reports it:
- Anything in the workbook that did not match what you saw (lesson and sentence):

**Lessons or flags that need fixing**

<!-- A flag that changed, a step that failed, an instruction that was unclear -->
