---
name: loop-setup
description: Add a coding loop to the current git repository (loop.sh, verify.sh, prompts, AGENTS.md, plan), filled in with this project's real build and test commands. Use only when the user asks to set up a coding loop.
---

# Set up a coding loop in this repository

The template files are in the `templates/` folder next to this SKILL.md.

1. **Check the repository.** It must be a git repository with a clean working
   tree and a git identity (`git config user.email`). If not, stop and say why.
2. **Find the real commands.** Read package.json, pyproject.toml, Makefile,
   go.mod, Cargo.toml, the CI config and the README. Find how to install, test,
   lint and typecheck. Run each command once and note which ones work.
3. **Copy the templates** to the repository root: loop.sh, verify.sh, loop.conf,
   PROMPT_plan.md, PROMPT_build.md, PROMPT_review.md, IMPLEMENTATION_PLAN.md,
   and AGENTS.md. Copy spec-template.md to specs/_template.md.
   Never overwrite an existing file. If one exists, show the difference and ask.
   - If AGENTS.md already exists, keep it and add any missing commands to it.
   - If there is no CLAUDE.md, copy the template (one line: `@AGENTS.md`) so
     every Claude Code version reads the same instructions as Codex and Cursor.
     If a CLAUDE.md exists without that import, add `@AGENTS.md` as its first line.
4. **Fill them in.**
   - verify.sh: replace the "not configured" line with the working commands
     from step 2, fastest first, each as `run <command>`.
   - AGENTS.md: the commands and the layout. Keep it under 40 lines.
   - loop.conf: set AGENT to the assistant the engineer uses (claude, codex or cursor).
     LOCKED_PATHS ships with the usual pytest and JavaScript test settings. Add the
     other configuration files the checks in verify.sh depend on (for example
     `package.json` or `Makefile`), so that a pass cannot change what the checks mean. If the project already keeps its
     acceptance tests in another folder, set ACCEPTANCE_DIR to it and use that
     name in AGENTS.md and PROMPT_build.md in place of tests/acceptance/.
   - loop.sh, Claude Code only: if a pass needs a shell command other than
     ./verify.sh, add it to `--allowedTools` in the claude preset.
5. **Finish the layout.** Run `chmod +x loop.sh verify.sh`. Add `.loop/` and
   the language's cache folders (for example `__pycache__/`, `node_modules/`)
   to .gitignore. Create specs/ and the acceptance folder (with a .gitkeep) if missing.
6. **Run ./verify.sh once** and report the result. Then run `git status --short`:
   apart from the files you added, nothing new may appear. If a check left a
   report or a cache behind, add it to .gitignore or change the command. The
   loop stops when a check changes the checkout.
7. **Stop without committing.** Show the list of new files and tell the
   engineer the next steps, in this order:
   1. review the files, then `git add -A && git commit -m "Add coding loop"`
   2. the loop-spec skill, to write the spec and acceptance tests
   3. commit them, then `git tag -f acceptance`. The tag approves the tests and
      locks verify.sh, loop.sh, loop.conf and PROMPT_review.md: changing one of
      them later takes a new commit and moving the tag
   4. `git switch -c loop/<topic>` (the loop refuses to build on main)
   5. `./loop.sh plan`, read the plan, commit it to approve it
   6. `./loop.sh build 10`
