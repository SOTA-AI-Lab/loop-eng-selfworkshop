---
name: Run report
about: Tell us what happened when you ran the loop with a real assistant
title: "Run report: <assistant> on <macOS or Linux>"
labels: run-report
---

Reports from real assistants help verify the preset and skill instructions.
Redact credentials, private code, and prompts before sharing logs.

If you ran `bash coding_loop_kit/live_check.sh <assistant>`, paste its record
here, add the model, and skip the fields the record already answers.

**Machine**

- Operating system and version:
- Workshop commit and date:
- Assistant and version (`claude --version`, `codex --version` or `cursor-agent --version`):
- Model and settings used:
- Output of `bash check_setup.sh`:

**What you ran**

<!-- For example: ./loop.sh plan, then ./loop.sh build 5, on the example project -->

- Exact preset or command, including timeout and budget settings:
- Initial check result and approved acceptance commit:

**What happened**

- Exit code and the last lines the loop printed:
- Final candidate, verification result, and review receipt if present:
- Number of passes, and cost if your assistant reports it:
- Elapsed time and any manual interventions:
- Anything in the workbook that did not match what you saw (lesson and sentence):

**Lessons or flags that need fixing**

<!-- A flag that changed, a step that failed, an instruction that was unclear -->
