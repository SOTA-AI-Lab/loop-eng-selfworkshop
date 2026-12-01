# No-account example for Markdown skill rules

From the workshop root, with Git, Bash, Python 3.10+, and pytest available:

```bash
bash coding_loop_kit/skill_example/run.sh
```

The script creates a disposable Git repository, installs the current loop kit,
and tags six synthetic field-visit cases and their deterministic scorer as
`acceptance`. A scripted assistant writes a two-task plan. The script commits
the plan, then runs two build passes and a fresh review without an assistant
CLI, model, or API key.

The incomplete rules pass four cases at first. The first build pass fixes the
follow-up action, leaving one failure. The second fixes incomplete visits.
Look for `verify=FAIL` on pass 1, `verify=pass` on pass 2, `review 1/2`, and
`loop: PASSED`. The final check reports `6 passed`. The reviewer checks that
the changes stay within the skill and plan and records its result for the
reviewed commit. The scorer and cases stay as approved.

The completed-visit case and three default-action cases cover regressions while
the two new routing cases turn green. The scorer reads only the fenced rules
block in the skill. This exercise measures those rules and leaves evaluation of
free-form prose or model behaviour to a separate model-backed check.

The script prints the temporary repository path. Open `skill/SKILL.md` there
to see the finished rules, or read `.loop/last_verify.txt` and `.loop/logs/` for
the check and pass results.
