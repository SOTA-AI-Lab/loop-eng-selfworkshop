#!/usr/bin/env bash
# Tests loop.sh, verify.sh, the installer and the example with a fake assistant.
# No model, no cost.   bash tests/test_loop.sh
set -uo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
TPL="$KIT/skills/loop-setup/templates"
FAKE_AGENT="bash $KIT/tests/fake_agent.sh"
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
check "the loop, not the assistant, commits each pass" 3 "$(commits "$d" 'loop(build) pass')" "git -C $d log --oneline | grep 'tick one task \[verify: pass\]' >/dev/null"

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
d=$(new_repo 1); cp "$TPL/PROMPT_review.md" "$d/"; (cd "$d" && git add -A && git commit -qm "add review prompt")
mkdir -p "$d/.git/hooks"
printf '#!/bin/sh\nexit 1\n' > "$d/.git/hooks/pre-commit"
chmod +x "$d/.git/hooks/pre-commit"
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=quiet $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "review and success require a committed build pass" 1 $? "grep -q 'could not commit the build pass' \"$d.out\" && ! grep -Eq '^loop: (review|PASSED)' \"$d.out\""

d=$(new_repo 2); cp "$TPL/PROMPT_review.md" "$d/"; (cd "$d" && git add -A && git commit -qm "add review prompt")
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=reviewer $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "review adds a task, the loop builds it, a second review passes" 0 $? "grep -q 'review added 1 task' $d.out && grep -q 'review 2/2' $d.out && grep -q 'pass 3/10' $d.out"

d=$(new_repo 1); cp "$TPL/PROMPT_review.md" "$d/"; (cd "$d" && git add -A && git commit -qm "add review prompt")
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="FAKE=meddler $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "a reviewer that edits code is set aside, not committed" 0 $? "[ \"\$(cat $d/app.txt)\" = app ] && git -C $d stash list | grep 'reviewer edits' >/dev/null"

d=$(new_repo 1); cp "$TPL/PROMPT_review.md" "$d/"; (cd "$d" && git add -A && git commit -qm "add review prompt")
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" REVIEW_AGENT_CMD="echo 'reviewer unavailable' >&2; exit 7" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 6: a failed reviewer cannot produce a pass" 6 $? "grep -q 'reviewer unavailable' \"$d/.loop/logs/\"*-review-1.err && ! grep -q '^loop: PASSED' \"$d.out\""

d=$(new_repo 1); cp "$TPL/PROMPT_review.md" "$d/"; (cd "$d" && git add -A && git commit -qm "add review prompt")
run_loop "$d" env FAKE=ticker AGENT_CMD="$FAKE_AGENT" MAX_REVIEWS=1 REVIEW_AGENT_CMD="FAKE=reviewer $FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 10
check "exit 2: fixing review findings requires another review" 2 $? "grep -q 'review 1/1' \"$d.out\" && grep -q 'pass 2/10' \"$d.out\" && ! grep -q '^loop: PASSED' \"$d.out\""

# --- Time limit ----------------------------------------------------------------
if command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1; then
  d=$(new_repo 1); run_loop "$d" env FAKE=sleeper PASS_TIMEOUT=1 AGENT_CMD="$FAKE_AGENT" VERIFY_CMD="$GENERIC_VERIFY" ./loop.sh build 1
  check "a hung pass is cut off by PASS_TIMEOUT" 2 $? "grep -q 'timed out after 1s' $d.out"
else
  echo "skip  pass time limit (no timeout command on this machine)"
fi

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
cat > "$stubs/agent" <<STUB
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

echo
echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
