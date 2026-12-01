#!/usr/bin/env bash
# Tests loop.sh, verify.sh, the installer and the example with a fake assistant.
# No model, no cost.   bash tests/test_loop.sh
set -uo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
TPL="$KIT/skills/loop-setup/templates"
printf -v FAKE_AGENT 'bash %q' "$KIT/tests/fake_agent.sh"
pass=0; failed=0

# In an extra condition, never end a pipeline with "grep -q": it exits at the first
# match, the command before it gets SIGPIPE, and under pipefail the check fails.
check() {  # name, expected exit code, actual exit code, [extra condition]
  if [ "$2" = "$3" ] && { [ $# -lt 4 ] || eval "$4"; }; then
    echo "ok    $1"; pass=$((pass + 1))
  else
    echo "FAIL  $1 (expected exit $2, got $3)"; failed=$((failed + 1))
  fi
}
gitq() { git -c user.email=t@example.com -c user.name=tester "$@"; }

new_repo() {  # throwaway repo on a work branch, with the loop files and N open tasks
  local dir; dir="$(mktemp -d)"
  cp "$TPL"/loop.sh "$TPL"/PROMPT_build.md "$TPL"/PROMPT_plan.md "$dir"/
  echo "app" > "$dir/app.txt"
  mkdir -p "$dir/tests/acceptance"
  cat > "$dir/tests/acceptance/test_app.py" <<'PY'
from pathlib import Path


def test_app_exists():
    assert Path("app.txt").is_file()
PY
  { echo "# Plan"; for ((i = 1; i <= $1; i++)); do echo "- [ ] task $i"; done; } > "$dir/IMPLEMENTATION_PLAN.md"
  (cd "$dir" && git init -q && git config user.email t@example.com && git config user.name tester \
     && git add -A && git commit -qm init && git tag acceptance && git checkout -q -b loop/test)
  echo "$dir"
}
# For the generic tests, "verified" means no open tasks remain.
GENERIC_VERIFY='! grep -q "^- \[ \]" IMPLEMENTATION_PLAN.md'
run_loop() { local out="$1.out"; (cd "$1" && shift && "$@" > "$out" 2>&1); }   # output kept outside the repo, so the tree stays clean
commits() { git -C "$1" log --oneline | grep -c "$2" || true; }

# --- Exits -------------------------------------------------------------------
d=$(new_repo 3); run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 0: passed after 3 passes" 0 $? "grep -q 'pass 3/10' $d.out && ! grep -q 'pass 4/' $d.out"
check "the loop, not the assistant, commits each pass" 3 "$(commits "$d" 'loop(build) pass')" "git -C $d log --oneline | grep 'tick one task' >/dev/null"

d=$(new_repo 3); run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 2
check "exit 2: budget exhausted after 2 passes" 2 $?

d=$(new_repo 5); run_loop "$d" env FAKE=ticker MAX_USD=1 AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 2: budget exhausted at \$1.20 of \$1" 2 $? "grep -q 'BUDGET EXHAUSTED (\$1.20 of \$1)' $d.out"

d=$(new_repo 3); run_loop "$d" env FAKE=stuck AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 3: no progress after 4 passes" 3 $? "grep -q 'pass 4/10' $d.out && ! grep -q 'pass 5/' $d.out"
check "the loop saves its check for the next pass" 0 0 "[ -f $d/.loop/last_verify.txt ]"

d=$(new_repo 3)
run_loop "$d" env FAKE=stuck AGENT_CMD="touch .loop/STOP; $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 4: stopped by operator" 4 $?

d=$(new_repo 1); mkdir -p "$d/.loop"; touch "$d/.loop/STOP"
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "a preexisting STOP prevents the first assistant call" 4 $? "! grep -q '^loop: pass ' '$d.out' && [ ! -e '$d/.loop/STOP' ]"

d=$(new_repo 3); run_loop "$d" env FAKE=asker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 5: a pass asks for approval and the loop halts" 5 $? "grep -q 'public API' $d.out && ! grep -q 'pass 2/' $d.out"
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 5: the loop will not restart until the question is answered" 5 $?

# --- Guards ------------------------------------------------------------------
d=$(new_repo 0); git -C "$d" tag -d acceptance >/dev/null
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan
check "plan mode works before acceptance approval and leaves the commit to a human" 0 $? "grep -q '^- \[ \] combine units' $d/IMPLEMENTATION_PLAN.md && [ -n \"\$(git -C $d status --porcelain)\" ]"
git -C "$d" tag acceptance
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "build refuses an unapproved (uncommitted) plan" 1 $? "grep -q 'Approve plan' $d.out"

d=$(new_repo 0); run_loop "$d" env AGENT_CMD="$FAKE_AGENT" ./loop.sh build
check "build refuses an empty plan" 1 $?

d=$(new_repo 2); (cd "$d" && git checkout -q -b main 2>/dev/null || git checkout -q main)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "build refuses to run on main" 1 $? "grep -q 'git switch -c' $d.out"

d=$(new_repo 1); git -C "$d" tag -d acceptance >/dev/null
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "build requires the acceptance tag before work starts" 1 $? "grep -q 'acceptance' \"$d.out\" && ! grep -q '^loop: pass ' \"$d.out\""

d=$(new_repo 1)
(cd "$d" && touch tests/acceptance/.gitkeep && git rm -q tests/acceptance/test_app.py \
  && git add tests/acceptance/.gitkeep && git commit -qm 'Keep only the placeholder' && git tag -f acceptance >/dev/null)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "build rejects an approved tree with only .gitkeep" 1 $? "grep -q 'acceptance' \"$d.out\" && ! grep -q '^loop: pass ' \"$d.out\""

d=$(new_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="git rm -qr tests/acceptance && $FAKE_AGENT" VERIFY_CMD=true ./loop.sh build 1
check "build rejects deleting acceptance tests even when the custom check passes" 2 $? "grep -q 'tests/acceptance' \"$d/.loop/last_verify.txt\" && ! grep -q '^loop: PASSED' \"$d.out\""

d=$(new_repo 2); run_loop "$d" env AGENT_CMD="echo 'not logged in' >&2; exit 1" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "an assistant that cannot start stops the loop at once, with its error" 1 $? "grep -q 'not logged in' $d.out && ! grep -q 'pass 2/' $d.out"

# --- Review gate ---------------------------------------------------------------
review_repo() {
  local dir; dir="$(new_repo "$1")"
  cp "$TPL/PROMPT_review.md" "$dir/"
  # The review prompt is a locked file, so it is approved with the tests.
  (cd "$dir" && git add -A && git commit -qm "add review prompt" && git tag -f acceptance >/dev/null)
  echo "$dir"
}

d=$(review_repo 1)
mkdir -p "$d/.git/hooks"
printf '#!/bin/sh\nexit 1\n' > "$d/.git/hooks/pre-commit"
chmod +x "$d/.git/hooks/pre-commit"
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "review and success require a committed build pass" 1 $? "grep -q 'could not commit the build pass' \"$d.out\" && ! grep -Eq '^loop: (review|PASSED)' \"$d.out\""

d=$(review_repo 2)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=reviewer $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "review adds a task, the loop builds it, a second review passes" 0 $? "grep -q 'review added 1 task' $d.out && grep -q 'review 2/2' $d.out && grep -q 'pass 3/10' $d.out"
candidate="$(git -C "$d" rev-parse HEAD)"
check "verification and clean review name the same final commit" 0 0 "grep -Fxq 'candidate $candidate' '$d/.loop/last_verify.txt' && grep -Fxq 'clean $candidate' '$d/.loop/review-result'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=meddler $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "a reviewer that edits code is set aside, not committed" 0 $? "[ \"\$(cat $d/app.txt)\" = app ] && git -C $d stash list | grep 'reviewer edits' >/dev/null"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="echo 'reviewer unavailable' >&2; exit 7" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 6: a failed reviewer cannot produce a pass" 6 $? "grep -q 'reviewer unavailable' \"$d/.loop/logs/\"*-review-1.err && ! grep -q '^loop: PASSED' \"$d.out\""

d=$(review_repo 1)
mkdir -p "$d/.loop"; printf 'stale\n' > "$d/.loop/review-result"
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD=true VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "a zero-exit reviewer must replace the stale receipt" 6 $? "[ ! -e '$d/.loop/review-result' ] && ! grep -q '^loop: PASSED' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="printf 'clean %s\n\n' \"\$(cat .loop/review-candidate)\" > .loop/review-result" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "a malformed review receipt is rejected" 6 $? "grep -q 'invalid review result' '$d.out' && ! grep -q '^loop: PASSED' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="printf 'clean %s\n' \"\$(git rev-parse HEAD^)\" > .loop/review-result" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "a review receipt for the wrong commit is rejected" 6 $? "grep -q 'invalid review result' '$d.out' && ! grep -q '^loop: PASSED' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="printf 'findings %s\n' \"\$(cat .loop/review-candidate)\" > .loop/review-result" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "a findings receipt requires real open review tasks" 6 $? "grep -q 'invalid review result' '$d.out' && ! grep -q '^loop: PASSED' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" MAX_REVIEWS=1 REVIEW_AGENT_CMD="FAKE=reviewer $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 2: fixing review findings requires another review" 2 $? "grep -q 'review 1/1' \"$d.out\" && grep -q 'pass 2/10' \"$d.out\" && ! grep -q '^loop: PASSED' \"$d.out\""

d=$(review_repo 1)
cat > "$d/.git/hooks/pre-commit" <<'HOOK'
#!/bin/sh
printf 'hook updated this file\n' > app.txt
git add app.txt
HOOK
chmod +x "$d/.git/hooks/pre-commit"
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD='grep -Fxq app app.txt' ./loop.sh build 1
result=$?
candidate="$(git -C "$d" rev-parse HEAD)"
check "verification checks the committed snapshot after Git hooks" 2 "$result" "grep -Fxq 'candidate $candidate' '$d/.loop/last_verify.txt' && grep -q 'verify=FAIL' '$d.out' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

# --- Time limit ----------------------------------------------------------------
d=$(new_repo 1); run_loop "$d" env FAKE=sleeper PASS_TIMEOUT=1 AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
check "a hung pass is cut off by PASS_TIMEOUT" 2 $? "grep -q 'timed out after 1s' $d.out"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker VERIFY_TIMEOUT=1 AGENT_CMD="$FAKE_AGENT" VERIFY_CMD='sleep 5' ./loop.sh build 2
check "a hung verifier stops with a logged timeout" 2 $? "grep -q 'verifier timed out' '$d/.loop/last_verify.txt' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker RUN_TIMEOUT=2 VERIFY_TIMEOUT=10 AGENT_CMD="$FAKE_AGENT" VERIFY_CMD='sleep 5' ./loop.sh build 2
check "the run deadline bounds a longer verifier allowance" 2 $? "grep -q 'BUDGET EXHAUSTED' '$d.out' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker MAX_USD=.40 AGENT_CMD="$FAKE_AGENT" VERIFY_CMD=true ./loop.sh build 2
check "the reported spend threshold prevents another paid operation" 2 $? "grep -q 'BUDGET EXHAUSTED' '$d.out' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(review_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD='touch .loop/STOP' ./loop.sh build 2
check "STOP after verification prevents a paid review" 4 $? "grep -q 'STOPPED by operator' '$d.out' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(new_repo 2)
python3 - "$d" "$FAKE_AGENT" <<'PY'
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

repo = Path(sys.argv[1])
started = repo / '.loop/verifying'
env = dict(os.environ, FAKE='ticker', AGENT_CMD=sys.argv[2],
           VERIFY_CMD='echo $$ >> .loop/verifying; sleep 30')
with open(f'{repo}.out', 'w') as console:
    loop = subprocess.Popen(['./loop.sh', 'build', '2'], cwd=repo, env=env,
                            stdout=console, stderr=console, start_new_session=True)
    try:
        deadline = time.monotonic() + 10
        while not (started.exists() and started.stat().st_size):
            if loop.poll() is not None or time.monotonic() >= deadline:
                raise RuntimeError('loop did not reach verification')
            time.sleep(0.02)
        os.killpg(loop.pid, signal.SIGINT)
        status = loop.wait(timeout=5)
    finally:
        if loop.poll() is None:
            for pid in started.read_text().splitlines() if started.exists() else []:
                try:
                    os.killpg(int(pid), signal.SIGKILL)
                except ProcessLookupError:
                    pass
            loop.kill()
            loop.wait()
sys.exit(status if status >= 0 else 128 - status)
PY
check "Ctrl-C during verification exits without another paid pass" 130 $? "! grep -q '^loop: pass 2/' '$d.out'"

# --- Assistant presets: is the prompt delivered the way each CLI expects? -------
stubs="$(mktemp -d)"
cat > "$stubs/claude" <<STUB
#!/usr/bin/env bash
case " \$* " in *" -p "*) ;; *) echo "claude stub: missing -p" >&2; exit 64 ;; esac
prompt="\$(cat)"; case "\$prompt" in *"Build pass"*) ;; *) echo "claude stub: no prompt on stdin" >&2; exit 65 ;; esac
FAKE=ticker exec bash "$KIT/tests/fake_agent.sh" < /dev/null
STUB
cat > "$stubs/codex" <<STUB
#!/usr/bin/env bash
[ "\$1" = exec ] || { echo "codex stub: first argument must be exec" >&2; exit 64; }
for last in "\$@"; do :; done; [ "\$last" = - ] || { echo "codex stub: last argument must be -" >&2; exit 64; }
prompt="\$(cat)"; case "\$prompt" in *"Build pass"*) ;; *) echo "codex stub: no prompt on stdin" >&2; exit 65 ;; esac
FAKE=ticker exec bash "$KIT/tests/fake_agent.sh" < /dev/null
STUB
cat > "$stubs/cursor-agent" <<STUB
#!/usr/bin/env bash
case " \$* " in *" -p "*) ;; *) echo "agent stub: missing -p" >&2; exit 64 ;; esac
for last in "\$@"; do :; done; case "\$last" in *"Build pass"*) ;; *) echo "agent stub: prompt must be the last argument" >&2; exit 65 ;; esac
FAKE=ticker exec bash "$KIT/tests/fake_agent.sh" < /dev/null
STUB
chmod +x "$stubs"/*
for a in claude codex cursor; do
  d=$(new_repo 2); run_loop "$d" env PATH="$stubs:$PATH" AGENT=$a VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
  check "AGENT=$a: the preset hands the prompt to the CLI correctly" 0 $? "grep -q 'assistant = $a' $d.out"
done

# Cursor's CLI also installs as "agent", and so does another assistant. These tests run with
# a PATH that holds only the tools the loop needs, so they can never reach a real assistant.
farm="$(mktemp -d)"
for tool in bash sh env git grep sed awk sort tr head tail date mkdir rm cat cmp dirname cksum touch sleep chmod; do
  ln -s "$(command -v "$tool")" "$farm/$tool"
done
printf '#!/bin/bash\nexec %q "$@"\n' "$(command -v python3)" > "$farm/python3"; chmod +x "$farm/python3"
impostor="$(mktemp -d)"
printf '#!/bin/bash\ncase "${1:-}" in --version) echo "grok 1.0.77"; exit 0 ;; esac\necho "impostor ran" >&2; exit 70\n' > "$impostor/agent"
chmod +x "$impostor/agent"
only_agent="$(mktemp -d)"; cp "$stubs/cursor-agent" "$only_agent/agent"
both="$(mktemp -d)"; cp "$impostor/agent" "$both/agent"; cp "$stubs/cursor-agent" "$both/cursor-agent"

d=$(new_repo 2); run_loop "$d" env PATH="$only_agent:$farm" AGENT=cursor VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "AGENT=cursor falls back to agent when that is the Cursor CLI's only name" 0 $? "grep -q 'assistant = cursor' $d.out"
d=$(new_repo 2); run_loop "$d" env PATH="$both:$farm" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "cursor-agent is used when a different tool owns the agent command" 0 $? "grep -q 'assistant = cursor' $d.out && ! grep -q 'impostor ran' $d/.loop/logs/*.err"
d=$(new_repo 2); run_loop "$d" env PATH="$impostor:$farm" AGENT=cursor VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "AGENT=cursor refuses a different tool that is installed as agent" 1 $? "grep -q 'grok 1.0.77' $d.out && ! grep -q '^loop: pass ' $d.out"
d=$(new_repo 2); run_loop "$d" env PATH="$impostor:$farm" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "auto-detection does not pick a different tool that is installed as agent" 1 $? "grep -q 'no assistant found' $d.out && grep -q 'grok 1.0.77' $d.out && ! grep -q '^loop: pass ' $d.out"

# --- Installer -------------------------------------------------------------------
h="$(mktemp -d)"; (HOME="$h" bash "$KIT/install-skills.sh" user claude codex > /dev/null 2>&1)
check "install-skills.sh user claude codex" 0 $? "[ -f $h/.claude/skills/agent-loop/SKILL.md ] && [ -f $h/.agents/skills/loop-setup/templates/loop.sh ]"
r="$(mktemp -d)"; (cd "$r" && bash "$KIT/install-skills.sh" repo cursor > /dev/null 2>&1)
check "install-skills.sh repo cursor" 0 $? "[ -f $r/.agents/skills/loop-spec/SKILL.md ]"

# --- The example project, end to end -----------------------------------------------
example_repo() {
  local dir; dir="$(mktemp -d)"
  cp -R "$KIT/example/." "$dir/"
  (cd "$dir" && git init -q && git config user.email t@example.com && git config user.name tester \
     && git add -A && git commit -qm "spec and acceptance tests" && git tag -f acceptance >/dev/null \
     && git checkout -q -b loop/duration)
  echo "$dir"
}
approve_plan() { (cd "$1" && git add IMPLEMENTATION_PLAN.md && git commit -qm "Approve plan"); }

d=$(example_repo); (cd "$d" && ./verify.sh > "$d.out" 2>&1)
check "example: verify fails before anything is built" 1 $?

d=$(example_repo); git -C "$d" rm -qr tests/acceptance
run_loop "$d" ./verify.sh
check "example: deleting the entire acceptance tree is rejected" 1 $? "grep -q 'tests/acceptance' \"$d.out\""

d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=builder AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 10
check "example: plan, approve, build in 2 passes, review, passed" 0 $? "grep -q 'verify=FAIL done=1' $d.out && grep -q 'review 1/2' $d.out && [ -s $d/.loop/review.diff ]"

d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=tamperer AGENT_CMD="$FAKE_AGENT" ./loop.sh build 10
check "example: edited acceptance tests are rejected" 3 $? "grep -q 'changed since' $d/.loop/last_verify.txt"

# --- Locked files: a pass must not be able to edit the gate it has to pass -------------
d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=cheater AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 2
check "a pass that rewrites verify.sh cannot pass" 2 $? "grep -q 'locked files changed.*verify.sh' '$d/.loop/last_verify.txt' && grep -q 'verify=FAIL' '$d.out' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=loop-rewriter AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 1
check "a pass that rewrites loop.sh cannot change the running loop" 2 $? "grep -q 'locked files changed.*loop.sh' '$d/.loop/last_verify.txt' && grep -q 'BUDGET EXHAUSTED (1 passes)' '$d.out' && ! grep -q '^loop: PASSED' '$d.out'"

d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
printf 'MAX_REVIEWS=0\nVERIFY_CMD=true\n' >> "$d/loop.conf"
(cd "$d" && git add loop.conf && git commit -qm 'Loosen the settings')
run_loop "$d" env FAKE=builder AGENT_CMD="$FAKE_AGENT" ./loop.sh build 3
check "a committed change to loop.conf stops the build until it is approved" 1 $? "grep -q 'locked files changed.*loop.conf' '$d.out' && ! grep -q '^loop: pass ' '$d.out'"
git -C "$d" tag -f acceptance >/dev/null
run_loop "$d" env FAKE=builder AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 3
check "moving the tag approves the change: the looser settings now apply" 0 $? "grep -q '^loop: PASSED' '$d.out' && ! grep -q 'loop: review ' '$d.out'"

# What the lock covers as shipped, what it does not, and how LOCKED_PATHS extends it.
d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=config-cheater AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 2
check "as shipped, the lock stops a pass that adds a conftest.py to skip the tests" 2 $? "grep -q 'locked files changed.*conftest.py' '$d/.loop/last_verify.txt' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(example_repo)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env LOCKED_PATHS=off FAKE=config-cheater AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 2
check "known limit: the lock covers only the names it is given (the same pass passes with LOCKED_PATHS=off)" 0 $? "grep -q '39 skipped' '$d/.loop/last_verify.txt' && grep -q '^loop: PASSED' '$d.out'"

d=$(mktemp -d); cp -R "$KIT/example/." "$d/"
printf 'LOCKED_PATHS="conftest.py"\n' >> "$d/loop.conf"
(cd "$d" && git init -q && git config user.email t@example.com && git config user.name tester \
   && git add -A && git commit -qm "spec, tests and settings" && git tag -f acceptance >/dev/null && git checkout -q -b loop/duration)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=config-cheater AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 2
check "a LOCKED_PATHS line you write in loop.conf replaces the shipped list and is enforced" 2 $? "grep -q 'locked files changed.*conftest.py' '$d/.loop/last_verify.txt' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

d=$(example_repo); approved="$(git -C "$d" rev-parse acceptance)"
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=config-cheater AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" \
  TRUSTED_VERIFY="$KIT/trusted/duration-verify.sh" TRUSTED_ACCEPTANCE_SHA="$approved" ./loop.sh build 2
check "trusted verification rejects the conftest.py cheat without any extra lock" 2 $? "grep -q ' failed' '$d/.loop/last_verify.txt' && ! grep -Eq '^loop: (review|PASSED)' '$d.out'"

# --- A check must leave the checkout as it found it ---------------------------------
d=$(mktemp -d); cp -R "$KIT/example/." "$d/"
python3 - "$d/verify.sh" <<'EDIT'
import sys
p = sys.argv[1]; s = open(p).read()
assert "run python3 -m pytest -q\n" in s
open(p, "w").write(s.replace("run python3 -m pytest -q\n", "run python3 -m pytest -q --junitxml=report.xml\n"))
EDIT
(cd "$d" && git init -q && git config user.email t@example.com && git config user.name tester \
   && git add -A && git commit -qm "spec and tests" && git tag -f acceptance >/dev/null && git checkout -q -b loop/duration)
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=builder AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" ./loop.sh build 5
check "a check that leaves a file behind stops the loop at once, with the file named" 1 $? "grep -q 'report.xml' '$d.out' && grep -q 'the check changed the checkout' '$d/.loop/last_verify.txt' && ! grep -q 'pass 2/' '$d.out' && [ -z \"\$(git -C '$d' ls-files report.xml)\" ]"

d=$(example_repo); approved="$(git -C "$d" rev-parse acceptance)"
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
printf 'exit 99\n' > "$d/loop.conf"
printf '#!/bin/sh\ntouch .loop/branch-verifier-ran\n' > "$d/verify.sh"
(cd "$d" && git add loop.conf verify.sh && git commit -qm 'Use a branch-local always-green verifier')
run_loop "$d" env FAKE=incomplete-builder AGENT_CMD="$FAKE_AGENT" \
  TRUSTED_VERIFY="$KIT/trusted/duration-verify.sh" TRUSTED_ACCEPTANCE_SHA="$approved" ./loop.sh build 1
check "trusted verification ignores checkout config and rejects incorrect code despite a green branch verifier" 2 $? "grep -q ' failed' '$d/.loop/last_verify.txt' && [ ! -e '$d/.loop/branch-verifier-ran' ] && ! grep -q '^loop: PASSED' '$d.out'"

d=$(example_repo); approved="$(git -C "$d" rev-parse acceptance)"
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
run_loop "$d" env FAKE=builder AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" VERIFY_CMD=false \
  TRUSTED_VERIFY="$KIT/trusted/duration-verify.sh" TRUSTED_ACCEPTANCE_SHA="$approved" ./loop.sh build 3
check "trusted verification uses approved tests and accepts the correct candidate" 0 $? "grep -q '39 passed' '$d/.loop/last_verify.txt' && grep -q '^loop: PASSED' '$d.out'"

d=$(example_repo); approved="$(git -C "$d" rev-parse acceptance)"
run_loop "$d" env FAKE=planner AGENT_CMD="$FAKE_AGENT" ./loop.sh plan; approve_plan "$d"
printf 'This branch replaces the approved review instructions.\n' > "$d/PROMPT_review.md"
(cd "$d" && git add PROMPT_review.md && git commit -qm 'Replace checkout review prompt')
run_loop "$d" env FAKE=builder AGENT_CMD="$FAKE_AGENT" \
  REVIEW_AGENT_CMD="grep -Fq 'Read the full committed candidate SHA' && FAKE=quiet $FAKE_AGENT < /dev/null" \
  TRUSTED_VERIFY="$KIT/trusted/duration-verify.sh" TRUSTED_ACCEPTANCE_SHA="$approved" ./loop.sh build 3
check "trusted review reads the approved prompt despite a different checkout prompt" 0 $? "grep -q '^loop: PASSED' '$d.out' && grep -Fq 'This branch replaces' '$d/PROMPT_review.md'"

# --- The acceptance folder is a setting ---------------------------------------
acc_repo() {  # new_repo with the approved tests in checks/approved, named in loop.conf
  local dir; dir="$(new_repo "$1")"
  (cd "$dir" && mkdir checks && git mv tests/acceptance checks/approved \
     && printf 'ACCEPTANCE_DIR="${ACCEPTANCE_DIR:-checks/approved}"\n' > loop.conf \
     && git add -A && git commit -qm "Keep the approved tests in checks/approved" && git tag -f acceptance >/dev/null)
  echo "$dir"
}
d=$(acc_repo 2); run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 5
check "ACCEPTANCE_DIR: the loop runs with the approved tests in another folder" 0 $? "grep -q '^loop: PASSED' '$d.out' && [ ! -e '$d/tests/acceptance' ]"

d=$(acc_repo 1)
run_loop "$d" env FAKE=ticker AGENT_CMD="echo '# weaker' >> checks/approved/test_app.py; $FAKE_AGENT" VERIFY_CMD=true ./loop.sh build 1
check "ACCEPTANCE_DIR: a pass that edits the configured folder is rejected" 2 $? "grep -q 'checks/approved is missing or changed' '$d/.loop/last_verify.txt' && ! grep -q '^loop: PASSED' '$d.out'"

d=$(acc_repo 1); run_loop "$d" env ACCEPTANCE_DIR=../outside FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD=true ./loop.sh build 1
check "ACCEPTANCE_DIR: a folder outside the repository is a setup error" 1 $? "grep -q 'ACCEPTANCE_DIR must be a folder inside the repository' '$d.out' && ! grep -q '^loop: pass ' '$d.out'"
run_loop "$d" env ACCEPTANCE_DIR="$d/checks/approved" FAKE=ticker AGENT_CMD="$FAKE_AGENT" VERIFY_CMD=true ./loop.sh build 1
check "ACCEPTANCE_DIR: an absolute path is a setup error" 1 $? "grep -q 'ACCEPTANCE_DIR must be a folder inside the repository' '$d.out'"

# The check template reads the same setting when a person runs it by hand.
d=$(acc_repo 1)
sed 's/^echo "verify.sh is not configured.*$/run true/' "$TPL/verify.sh" > "$d/verify.sh"; chmod +x "$d/verify.sh"
(cd "$d" && git add -A && git commit -qm "Add the check" && git tag -f acceptance >/dev/null)
(cd "$d" && ./verify.sh > "$d.out" 2>&1)
check "verify.sh run by hand reads ACCEPTANCE_DIR from loop.conf" 0 $?
echo '# weaker' >> "$d/checks/approved/test_app.py"; (cd "$d" && ./verify.sh > "$d.out" 2>&1)
check "verify.sh run by hand fails when the configured folder changed" 1 $? "grep -q 'checks/approved is missing or changed' '$d.out'"

echo
echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
