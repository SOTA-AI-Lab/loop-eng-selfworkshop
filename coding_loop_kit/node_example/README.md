# No-account example on a Node project

The loop does not care what language your project is written in. It needs one
command that decides whether the work is acceptable. Here that command is
`npm test`, on a project with no dependencies.

From the workshop root, with Git, Bash, Python 3.10+ and Node 18 or later:

```bash
bash coding_loop_kit/node_example/run.sh
```

The script creates a disposable Git repository from `fixture/`, a small
project with a spec for `slugify(title)` and 15 acceptance tests, but no
`src/slug.js` yet. It then takes the steps you would take in your own
repository:

1. `add-to-repo.sh` adds the loop files and keeps the three the project
   already has: `verify.sh`, `AGENTS.md` and `loop.conf`.
2. Everything is committed and tagged `acceptance`. `harness_check.sh` reports
   rung 5 of 5.
3. `./verify.sh` fails, because the module does not exist.
4. A scripted assistant writes a two-task plan, and the script approves it
   with a commit.
5. Two build passes and a review run, with no assistant CLI, model or API key.

Look for `verify=FAIL` on pass 1, `verify=pass` on pass 2, `review 1/2` and
`loop: PASSED`. The final check reports 15 passing tests.

## What to read in the fixture

| File | Why it is worth a look |
| --- | --- |
| `verify.sh` | The template with one line filled in: `run npm test --silent` |
| `loop.conf` | `LOCKED_PATHS` names `package.json`. The check runs through that file, so a pass that rewrites the `test` script would otherwise pass. With the lock, it fails with "locked files changed" |
| `tests/acceptance/slug.test.js` | Fixed examples, 50 random titles on every run, and both error paths, using Node's built-in test runner |
| `AGENTS.md` | The commands a pass needs, in 17 lines |

The scripted reviewer can only check scope: the change stays in `src/slug.js`
and the plan. A real reviewer reads the diff for intent.

The script prints the temporary repository path. Open `src/slug.js` there to
see the result, or read `.loop/last_verify.txt` and `.loop/logs/`.

## Use it as a starting point

For your own JavaScript or TypeScript project, the pieces to copy are the one
line in `verify.sh` (add your lint and typecheck commands after it) and the
`LOCKED_PATHS` setting, extended with whatever your checks read:
`package.json`, `tsconfig.json`, your test runner's configuration.
