#!/usr/bin/env bash
# Tests harness_check.sh and add-to-repo.sh. No model, no cost.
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

n="$(mktemp -d)"; (cd "$n" && bash "$KIT/add-to-repo.sh" > "$n.add" 2>&1); rc=$?
check "add-to-repo refuses a folder that is not a git repository" "[ $rc -ne 0 ] && [ ! -e $n/loop.sh ]"

echo
echo "$pass passed, $failed failed"
[ "$failed" -eq 0 ]
