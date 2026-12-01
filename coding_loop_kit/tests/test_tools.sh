#!/usr/bin/env bash
# Tests check_setup.sh, harness_check.sh and add-to-repo.sh. No model, no cost.
#   bash tests/test_tools.sh
set -uo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; failed=0
check() {  # name, condition
  if eval "$2"; then echo "ok    $1"; pass=$((pass + 1)); else echo "FAIL  $1"; failed=$((failed + 1)); fi
}
new_repo() {
  local dir; dir="$(mktemp -d)"
  (cd "$dir" && git init -q && git config user.email t@example.com && git config user.name tester \
     && echo "app" > app.txt && git add -A && git commit -qm init)
  echo "$dir"
}
level() { (cd "$1" && bash "$KIT/harness_check.sh") > "$1.out" 2>&1; grep -o 'You are on rung [0-9]' "$1.out" | grep -o '[0-9]'; }

d=$(new_repo)
check "an empty repository is on rung 0, and is pointed at rung 1" "[ \"\$(level $d)\" = 0 ] && grep -q 'Next: Instruction file' $d.out"

(cd "$d" && bash "$KIT/add-to-repo.sh" > "$d.add" 2>&1)
check "add-to-repo copies the loop files and commits nothing" "[ -x $d/loop.sh ] && [ -f $d/PROMPT_review.md ] && [ -f $d/specs/_template.md ] && [ -f $d/CLAUDE.md ] && grep -q '^.loop/' $d/.gitignore && [ \"\$(git -C $d log --oneline | wc -l | tr -d ' ')\" = 1 ]"
check "copied templates do not count until you fill them in: still rung 0" "[ \"\$(level $d)\" = 0 ] && grep -q 'placeholders' $d.out"

echo "my own notes" > "$d/AGENTS.md"; (cd "$d" && bash "$KIT/add-to-repo.sh" > "$d.add" 2>&1)
check "running it again never overwrites your files" "[ \"\$(cat $d/AGENTS.md)\" = 'my own notes' ] && grep -q 'Kept:.*AGENTS.md' $d.add"
check "a filled-in instruction file with an unconfigured verify.sh: rung 1" "[ \"\$(level $d)\" = 1 ] && grep -q 'not configured' $d.out"

python3 - "$d/verify.sh" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read().splitlines()
s = ["run true" if "verify.sh is not configured" in line else line for line in s]
open(p, "w").write("\n".join(s) + "\n")
PY
check "a configured verify.sh: rung 2, next is locked acceptance tests" "[ \"\$(level $d)\" = 2 ] && grep -q 'Next: Locked acceptance tests' $d.out"

echo "def test_one(): assert True" > "$d/tests/acceptance/test_one.py"
check "tests that are not tagged do not count" "[ \"\$(level $d)\" = 2 ] && grep -q 'not locked' $d.out"
(cd "$d" && git add -A && git commit -qm "loop files and tests" && git tag -f acceptance >/dev/null)
check "tagged acceptance tests, loop and review prompt: rung 5" "[ \"\$(level $d)\" = 5 ]"

rm "$d/PROMPT_review.md"
check "without the review prompt: rung 4" "[ \"\$(level $d)\" = 4 ] && grep -q 'Next: Fresh-context review' $d.out"

e="$(mktemp -d)"; cp -R "$KIT/example/." "$e/"
(cd "$e" && git init -q && git config user.email t@example.com && git config user.name tester && git add -A && git commit -qm init && git tag -f acceptance >/dev/null)
check "the example project is on rung 5" "[ \"\$(level $e)\" = 5 ]"

s="$(mktemp -d)/project with spaces"; mkdir -p "$s"; cp -R "$KIT/example/." "$s/"
(cd "$s" && git init -q && git config user.email t@example.com && git config user.name tester && git add -A && git commit -qm init && git tag -f acceptance >/dev/null && mkdir -p src/feature)
(cd "$s" && bash "$KIT/harness_check.sh") > "$s.root" 2>&1
(cd "$s/src/feature" && bash "$KIT/harness_check.sh") > "$s.nested" 2>&1
check "harness_check reports the same ladder from a subdirectory, with spaces in the path" "cmp -s \"$s.root\" \"$s.nested\" && grep -q 'rung 5 of 5' \"$s.nested\""

r=$(new_repo); mkdir -p "$r/src"; (cd "$r/src" && bash "$KIT/add-to-repo.sh" > "$r.add" 2>&1)
check "add-to-repo run from a subdirectory puts the files at the repository root" "[ -x $r/loop.sh ] && [ ! -e $r/src/loop.sh ] && [ -d $r/tests/acceptance ]"

n="$(mktemp -d)"; (cd "$n" && bash "$KIT/add-to-repo.sh" > "$n.add" 2>&1); rc=$?
check "add-to-repo refuses a folder that is not a git repository" "[ $rc -ne 0 ] && [ ! -e $n/loop.sh ]"

# Restrict PATH and Git config so the setup checks never depend on installed assistants or a user's identity.
setup_dir="$(mktemp -d)"
setup_python="$(command -v python3)"
mkdir -p "$setup_dir/bin" "$setup_dir/repo"
for tool in git grep head uname; do
  ln -s "$(command -v "$tool")" "$setup_dir/bin/$tool"
done
cat > "$setup_dir/bin/python3" <<'PYTHON'
#!/bin/bash
if [ "${SETUP_TEST_SKIP_SITE:-0}" -eq 1 ]; then exec "$SETUP_TEST_PYTHON" -S "$@"; fi
exec "$SETUP_TEST_PYTHON" "$@"
PYTHON
chmod +x "$setup_dir/bin/python3"
git -C "$setup_dir/repo" init -q
run_setup() {
  (cd "$setup_dir/repo" && GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    SETUP_TEST_PYTHON="$setup_python" PATH="$setup_dir/bin" /bin/bash "$KIT/../check_setup.sh" "$@") > "$setup_dir/out" 2>&1
}

run_setup --scripted; rc=$?
check "scripted setup is ready without a Git identity or assistant" "[ $rc -eq 0 ] && grep -q '^Ready:' \"$setup_dir/out\""

git -C "$setup_dir/repo" config --local user.name 'Setup Test'
git -C "$setup_dir/repo" config --local user.email setup@example.invalid
run_setup; rc=$?
check "live setup still requires an assistant CLI" "[ $rc -eq 1 ] && grep -q 'MISSING  an assistant CLI' \"$setup_dir/out\" && ! grep -q 'MISSING  git identity' \"$setup_dir/out\""

printf '#!/bin/bash\ncase "${1:-}" in --version) echo "grok 1.0.77" ;; esac\n' > "$setup_dir/bin/agent"
chmod +x "$setup_dir/bin/agent"
run_setup; rc=$?
check "a different tool installed as agent is not counted as the Cursor CLI" "[ $rc -eq 1 ] && grep -q 'MISSING  an assistant CLI' \"$setup_dir/out\" && grep -q 'another tool (grok 1.0.77)' \"$setup_dir/out\""
rm "$setup_dir/bin/agent"

printf '#!/bin/bash\nexit 99\n' > "$setup_dir/bin/cursor-agent"
chmod +x "$setup_dir/bin/cursor-agent"
run_setup; rc=$?
check "live setup accepts the Cursor CLI by its cursor-agent name" "[ $rc -eq 0 ] && grep -q 'cursor-agent is on your PATH' \"$setup_dir/out\""
rm "$setup_dir/bin/cursor-agent"

printf '#!/bin/bash\nexit 99\n' > "$setup_dir/bin/codex"
chmod +x "$setup_dir/bin/codex"
run_setup; rc=$?
check "live setup accepts a repository-local Git identity" "[ $rc -eq 0 ] && grep -q '^Ready:' \"$setup_dir/out\""

SETUP_TEST_SKIP_SITE=1 PYTHONPATH= run_setup --scripted; rc=$?
check "scripted setup still requires pytest" "[ $rc -eq 1 ] && grep -q 'MISSING  pytest' \"$setup_dir/out\""

# --- The acceptance folder is a setting ---------------------------------------
d=$(new_repo)
(cd "$d" && ACCEPTANCE_DIR=spec/acceptance bash "$KIT/add-to-repo.sh" > "$d.add" 2>&1)
check "add-to-repo: ACCEPTANCE_DIR names the folder in the new files" "[ -f $d/spec/acceptance/.gitkeep ] && [ ! -e $d/tests/acceptance ] && grep -q 'ACCEPTANCE_DIR:-spec/acceptance}' $d/loop.conf && grep -q 'spec/acceptance' $d/PROMPT_build.md && grep -q 'spec/acceptance' $d/AGENTS.md && ! grep -rq 'tests/acceptance' $d/loop.conf $d/PROMPT_build.md $d/AGENTS.md $d/specs/_template.md"

echo "my own notes" > "$d/AGENTS.md"
sed 's/^echo "verify.sh is not configured.*$/run true/' "$d/verify.sh" > "$d/verify.tmp" && mv "$d/verify.tmp" "$d/verify.sh" && chmod +x "$d/verify.sh"
echo "it works" > "$d/spec/acceptance/first.spec"
check "harness_check reads the folder from loop.conf: untagged tests there do not count" "[ \"\$(level $d)\" = 2 ] && grep -q 'not locked' $d.out"
(cd "$d" && git add -A && git commit -qm "loop files and tests" && git tag -f acceptance >/dev/null)
check "harness_check reads the folder from loop.conf: rung 5" "[ \"\$(level $d)\" = 5 ] && grep -q 'spec/acceptance/ (1 file)' $d.out"

check "harness_check notes when LOCKED_PATHS names no file that exists" "grep -q 'note: LOCKED_PATHS names no file that exists here' $d.out && ! grep -q 'also locked' $d.out"
echo '{}' > "$d/package.json"
printf 'LOCKED_PATHS="${LOCKED_PATHS:-package.json jest.config.js}"  # what "npm test" depends on\n' >> "$d/loop.conf"
check "harness_check lists the locked files that exist" "[ \"\$(level $d)\" = 5 ] && grep -q 'also locked: package.json\$' $d.out && ! grep -q 'note: ' $d.out"
printf 'LOCKED_PATHS=""\n' >> "$d/loop.conf"
check "harness_check notes that nothing else is locked when LOCKED_PATHS is empty" "[ \"\$(level $d)\" = 5 ] && grep -q 'note: the tag locks these tests' $d.out && ! grep -q 'also locked' $d.out"
sed '$d' "$d/loop.conf" > "$d/loop.conf.tmp" && mv "$d/loop.conf.tmp" "$d/loop.conf"

echo 'touch conf-was-run' >> "$d/loop.conf"
check "harness_check reads loop.conf as text and never runs it" "[ \"\$(level $d)\" = 5 ] && [ ! -e $d/conf-was-run ]"

d=$(new_repo); echo '# mine' > "$d/loop.conf"; (cd "$d" && ACCEPTANCE_DIR=spec/acceptance bash "$KIT/add-to-repo.sh" > "$d.add" 2>&1)
check "add-to-repo: an existing loop.conf is kept, with a note to set the folder in it" "[ \"\$(cat $d/loop.conf)\" = '# mine' ] && grep -q 'Note:  loop.conf was already there' $d.add && [ -f $d/spec/acceptance/.gitkeep ]"

d=$(new_repo); (cd "$d" && ACCEPTANCE_DIR=../elsewhere bash "$KIT/add-to-repo.sh" > "$d.add" 2>&1); rc=$?
check "add-to-repo refuses a folder outside the repository and copies nothing" "[ $rc -eq 1 ] && grep -q 'ACCEPTANCE_DIR must be a folder inside' $d.add && [ ! -e $d/loop.sh ]"

# --- live_check.sh: the record of a run with a real assistant -----------------
# The stubs come first on PATH, so these tests never reach a real assistant.
lc="$(mktemp -d)"; mkdir "$lc/bin"
cat > "$lc/bin/claude" <<STUB
#!/usr/bin/env bash
case "\${1:-}" in
  --version) echo "9.9.9 (Claude Code stub)"; exit 0 ;;
  --help)
    printf '%s\n' '  -p, --print                   Print the response and exit' '  --output-format <format>' \
      '  --permission-mode <mode>' '  --allowedTools, --allowed-tools <tools...>' '  --max-turns <n>' \
      '  --max-budget-usd <amount>' | grep -v -- "\${STUB_DROP:-no-such-flag}"
    exit 0 ;;
esac
exec bash "$KIT/tests/fake_live_agent.sh"
STUB
printf '#!/bin/sh\necho "2026.11.30-stub"\n' > "$lc/bin/cursor-agent"
chmod +x "$lc/bin/claude" "$lc/bin/cursor-agent"
live() { (cd "$lc" && PATH="$lc/bin:$PATH" bash "$KIT/live_check.sh" "$@") > "$lc/out" 2>&1; }  # records land in $lc

live; rc=$?
check "live_check without an assistant prints its usage" "[ $rc -eq 1 ] && grep -q 'live_check.sh claude --flags' $lc/out"

live claude --flags; rc=$?
check "live_check --flags: every flag of the preset is found in the help text" "[ $rc -eq 0 ] && [ \"\$(grep -c '^  ok ' $lc/out)\" = 6 ] && grep -q '9.9.9 (Claude Code stub)' $lc/out"
STUB_DROP=--max-turns live claude --flags; rc=$?
check "live_check --flags: a flag missing from the help text is reported" "[ $rc -eq 1 ] && grep -q '^  MISSING  --max-turns' $lc/out && [ \"\$(grep -c '^  ok ' $lc/out)\" = 5 ]"

live cursor; rc=$?
check "live_check refuses the Cursor preset until you say it runs in a container or VM" "[ $rc -eq 1 ] && grep -q 'container or VM' $lc/out && ! grep -q 'planning' $lc/out"

python3 - "$KIT" <<'PY'
import re, sys
kit = sys.argv[1]
loop = open(f"{kit}/skills/loop-setup/templates/loop.sh").read()
live = open(f"{kit}/live_check.sh").read()
same = True
for name in ("claude", "codex", "cursor"):
    preset = re.search(rf"^    {name}\)\s+echo (.*) ;;$", loop, re.M).group(1)
    passed = set(re.findall(r"(?<![\w-])(--?[A-Za-z][A-Za-z-]*)", preset))
    listed = set(re.search(rf'^    {name}\)\s+echo "(.*)" ;;$', live, re.M).group(1).split())
    if passed != listed:
        print(f"{name}: the preset passes {sorted(passed)}, live_check lists {sorted(listed)}")
        same = False
sys.exit(0 if same else 1)
PY
check "live_check lists exactly the flags the presets in loop.sh pass" "[ $? -eq 0 ]"

# A whole run through the claude preset, with the stub as the assistant. AGENT_CMD=false
# would fail every pass if the check used it instead of the preset.
FAKE_COST=0 AGENT_CMD=false live claude --passes 3; rc=$?
check "live_check: a run through the preset passes and prints its record" "[ $rc -eq 0 ] && grep -q '^| Result | PASSED |' $lc/out && grep -q '39 passed' $lc/out && grep -q 'clean, for the final commit' $lc/out && grep -q '^| Assistant | claude: 9.9.9' $lc/out && grep -q '^| Approved tests and locked files | unchanged |' $lc/out && ! grep -q 'scratch project and its logs' $lc/out && grep -q '^| Result | PASSED |' $lc/live-check-claude-*.md && grep -q \"Record saved to $lc/live-check-claude-\" $lc/out"

rm -f "$lc"/live-check-*.md
FAKE_COST=0 FAKE_LIVE_BUILD=stuck live claude --passes 2 --no-save; rc=$?
check "live_check: a run that does not pass says why and keeps its logs" "[ $rc -eq 1 ] && grep -q '^| Result | FAILED: the build exited 2; the check fails at the final commit' $lc/out && grep -q 'scratch project and its logs are in' $lc/out && ! ls $lc/live-check-*.md >/dev/null 2>&1"

echo
echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
