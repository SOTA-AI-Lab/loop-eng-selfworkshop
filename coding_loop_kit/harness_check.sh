#!/usr/bin/env bash
# harness_check.sh: which rungs of the harness ladder does this repository have?
# Read-only: it looks at files and git tags and changes nothing.
# Run it from anywhere inside a git repository:
#   bash /path/to/coding_loop_kit/harness_check.sh
set -u
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "harness_check: run this inside a git repository" >&2; exit 1; }
# The harness lives at the root of the repository, wherever this was called from.
cd "$(git rev-parse --show-toplevel)" || exit 1

level=0; climbing=1; next_name=""; next_how=""; next_lesson=""
rung() {  # number, name, ok(0/1), detail, how-to-add, lesson
  if [ "$3" -eq 1 ]; then
    printf '  [x] %s  %-28s %s\n' "$1" "$2" "$4"
    [ "$climbing" -eq 0 ] || level="$1"
  else
    printf '  [ ] %s  %-28s %s\n' "$1" "$2" "$4"
    if [ "$climbing" -eq 1 ]; then climbing=0; next_name="$2"; next_how="$5"; next_lesson="$6"; fi
  fi
}

echo "Harness ladder for: $(basename "$(git rev-parse --show-toplevel)")"

# 1. Instructions every session reads
instr=""
for f in AGENTS.md CLAUDE.md; do [ -f "$f" ] && { instr="$f"; break; }; done
if [ -z "$instr" ] && [ -n "$(find .cursor/rules -name '*.mdc' 2>/dev/null | head -n 1)" ]; then instr=".cursor/rules/"; fi
if [ -n "$instr" ] && [ -f "$instr" ] && grep -q '<command>' "$instr"; then
  rung 1 "Instruction file" 0 "$instr still has <command> placeholders from the template" \
    "replace each <command> and <path> in $instr with what this project really uses" "Lesson 6"
elif [ -n "$instr" ]; then
  detail="$instr"
  if [ -f "$instr" ]; then
    lines=$(wc -l < "$instr" | tr -d ' ')
    detail="$instr ($lines lines)"
    [ "$lines" -le 80 ] || detail="$detail: long, and every session pays for it"
  fi
  rung 1 "Instruction file" 1 "$detail" "" ""
else
  rung 1 "Instruction file" 0 "no AGENTS.md, CLAUDE.md or .cursor/rules/*.mdc" \
    "write AGENTS.md with your exact install, test, lint and typecheck commands (template: skills/loop-setup/templates/AGENTS.md)" "Lesson 6"
fi

# 2. One command that decides whether work is acceptable
if [ -x verify.sh ] && ! grep -q "verify.sh is not configured" verify.sh; then
  rung 2 "One check command" 1 "verify.sh" "" ""
elif [ -f verify.sh ]; then
  rung 2 "One check command" 0 "verify.sh exists but is not configured or not executable" \
    "put your real test, lint and typecheck commands in verify.sh, then: chmod +x verify.sh" "Lesson 8"
else
  rung 2 "One check command" 0 "no verify.sh" \
    "add verify.sh (bash /path/to/coding_loop_kit/add-to-repo.sh) and fill in your commands" "Lesson 8"
fi

# 3. Acceptance tests the agent cannot quietly change
# Their folder and the other locked files: the environment, then loop.conf, then the default.
# loop.conf is read as text, not run: this script changes nothing and runs nothing.
conf_value() {  # name of a setting in loop.conf, written as NAME="${NAME:-value}" or NAME="value"
  [ -f loop.conf ] || return 0
  sed -n "s/^$1=//p" loop.conf | sed -n '$p' |
    sed -e 's/[[:space:]]*#.*$//' -e 's/^"//' -e 's/"$//' -e "s/^\${$1:-//" -e 's/}$//'
}
acc="${ACCEPTANCE_DIR:-$(conf_value ACCEPTANCE_DIR)}"
acc="${acc:-tests/acceptance}"; acc="${acc%/}"
locked="${LOCKED_PATHS:-$(conf_value LOCKED_PATHS)}"
present=""   # the locked names that exist here; the others only stop a pass from creating them
set -f
for locked_path in $locked; do
  case "$locked_path" in
    :*) present="$present $locked_path" ;;
    *) [ ! -e "$locked_path" ] || present="$present $locked_path" ;;
  esac
done
set +f
present="${present# }"
tests=0
if [ -d "$acc" ]; then tests=$(find "$acc" -type f ! -name .gitkeep ! -path '*/__pycache__/*' | wc -l | tr -d ' '); fi
noun=files; [ "$tests" -ne 1 ] || noun=file
tagged=0; git rev-parse -q --verify refs/tags/acceptance >/dev/null 2>&1 && tagged=1
if [ "$tests" -gt 0 ] && [ "$tagged" -eq 1 ]; then
  rung 3 "Locked acceptance tests" 1 "$acc/ ($tests $noun), tag: acceptance${present:+, also locked: $present}" "" ""
  if grep -q LOCKED_PATHS loop.sh 2>/dev/null; then
    if [ -z "$locked" ]; then
      echo "         note: the tag locks these tests and the loop's own files, nothing else. Name the files"
      echo "         your check depends on (test settings, package.json) in LOCKED_PATHS in loop.conf. Lesson 9."
    elif [ -z "$present" ]; then
      echo "         note: LOCKED_PATHS names no file that exists here, so it only stops a pass from creating"
      echo "         them. Add the files your check depends on (package.json, a Makefile) in loop.conf. Lesson 9."
    fi
  fi
elif [ "$tests" -gt 0 ]; then
  rung 3 "Locked acceptance tests" 0 "tests exist but are not locked" \
    "review and commit them, then: git tag -f acceptance" "Lesson 9"
else
  rung 3 "Locked acceptance tests" 0 "no files in $acc/" \
    "write a spec and its tests (the loop-spec skill does both), commit, then: git tag -f acceptance" "Lessons 3 and 9"
fi

# 4. A loop that stops on a condition
if [ -x loop.sh ] && [ -f PROMPT_build.md ] && [ -f PROMPT_plan.md ]; then
  rung 4 "Loop with exits" 1 "loop.sh, PROMPT_plan.md, PROMPT_build.md" "" ""
else
  rung 4 "Loop with exits" 0 "loop.sh or its prompts are missing" \
    "bash /path/to/coding_loop_kit/add-to-repo.sh, or run the loop-setup skill" "Lessons 4, 10 and 11"
fi

# 5. A reviewer that did not write the code
if [ -f PROMPT_review.md ]; then
  rung 5 "Fresh-context review" 1 "PROMPT_review.md" "" ""
else
  rung 5 "Fresh-context review" 0 "no PROMPT_review.md" \
    "copy skills/loop-setup/templates/PROMPT_review.md to the repository root" "Lessons 10 and 11"
fi

echo
if [ -n "$next_name" ]; then
  echo "You are on rung $level of 5. Next: $next_name."
  echo "  How:      $next_how"
  echo "  Workbook: $next_lesson"
else
  echo "You are on rung 5 of 5."
fi
echo "Rung 6, safe unattended runs, is a decision and not a file: a sandbox, a budget and a rule for who reviews. See Lesson 12."
