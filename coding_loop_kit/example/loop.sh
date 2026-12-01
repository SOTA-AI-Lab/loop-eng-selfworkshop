#!/usr/bin/env bash
# loop.sh: run a coding assistant in a loop, one fresh session per pass, until
# the work passes the loop's own check, the budget runs out, progress stops,
# or a pass asks for a human.
#
#   ./loop.sh plan [N]    write or refresh IMPLEMENTATION_PLAN.md (default N=1)
#   ./loop.sh build [N]   work through the plan, one task per pass (default N=10)
#
# What the loop does that a prompt cannot:
#   - runs ./verify.sh itself after every pass; a pass saying "done" counts for nothing
#   - commits each pass to the current work branch; passes never commit or push
#   - runs a fresh-context review before it declares success
#   - stops with a reason you can act on (exit codes below)
#
# Exit codes
#   0  passed (build: approved tests intact, verify passes, no open tasks,
#              and review passed if enabled)
#   2  budget exhausted (passes or dollars)
#   3  no progress for PATIENCE passes
#   4  stopped by operator (touch .loop/STOP to stop after the current pass)
#   5  needs approval (a pass wrote its question to .loop/NEEDS_APPROVAL)
#   6  review failed (see the review logs)
#   1  setup error
#
# Settings: environment variables, or loop.conf in the repository root
#   AGENT             claude | codex | cursor (default: the first one installed)
#   AGENT_CMD         full command for one pass; reads the prompt on stdin (overrides AGENT)
#   REVIEW_AGENT_CMD  command for the review pass (default: same as AGENT_CMD)
#   VERIFY_CMD        the loop's own check (default ./verify.sh)
#   PATIENCE          passes allowed without progress (default 3)
#   MAX_USD           total spend cap; needs an assistant that reports cost (default 20)
#   MAX_REVIEWS       review passes per run (default 2; 0 turns review off)
#   PASS_TIMEOUT      seconds one pass may run, if `timeout` is installed (default 1800)
#   ALLOW_MAIN=1      allow running on main or master (not recommended)
set -uo pipefail

MODE="${1:-build}"
case "$MODE" in
  plan)  DEFAULT_PASSES=1 ;;
  build) DEFAULT_PASSES=10 ;;
  *) echo "usage: $0 plan|build [max_passes]" >&2; exit 1 ;;
esac

die() { echo "loop: $*" >&2; exit 1; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "run this inside a git repository"
# shellcheck disable=SC1091
if [ -f loop.conf ]; then . ./loop.conf; fi

MAX_PASSES="${2:-$DEFAULT_PASSES}"
PATIENCE="${PATIENCE:-3}"
MAX_USD="${MAX_USD:-20}"
MAX_REVIEWS="${MAX_REVIEWS:-2}"
PASS_TIMEOUT="${PASS_TIMEOUT:-1800}"
VERIFY_CMD="${VERIFY_CMD:-./verify.sh}"
PLAN="IMPLEMENTATION_PLAN.md"
PROMPT_FILE="PROMPT_${MODE}.md"
ACCEPTANCE_DIR="tests/acceptance"
REVIEW_PROMPT="PROMPT_review.md"
REVIEW_ENABLED=0
if ! [ "$MAX_REVIEWS" -ge 0 ] 2>/dev/null; then
  die "MAX_REVIEWS must be a nonnegative integer"
fi
if [ "$MAX_REVIEWS" -gt 0 ] && [ -f "$REVIEW_PROMPT" ]; then REVIEW_ENABLED=1; fi

check_acceptance() {
  local tagged status
  tagged="$(git rev-parse -q --verify 'refs/tags/acceptance^{commit}' || true)"
  if [ "$tagged" != "$APPROVED_ACCEPTANCE" ]; then
    echo "FAIL: the acceptance tag moved or is missing. Restore the approved tag before retrying."
    return 1
  fi
  if [ ! -d "$ACCEPTANCE_DIR" ] ||
     ! git diff --quiet "$APPROVED_ACCEPTANCE" -- "$ACCEPTANCE_DIR" ||
     ! status="$(git status --porcelain --untracked-files=all -- "$ACCEPTANCE_DIR")" ||
     [ -n "$status" ]; then
    echo "FAIL: $ACCEPTANCE_DIR is missing or changed since the approved acceptance commit."
    return 1
  fi
}

# One pass = one fresh, non-interactive session. Each preset reads the prompt on stdin.
preset() {
  case "$1" in
    # Edits allowed; shell limited to the commands listed. Add your test commands to the list.
    claude) echo 'claude -p --output-format json --permission-mode acceptEdits --allowedTools "Bash(./verify.sh),Bash(git diff *),Bash(git status)" --max-turns 60 --max-budget-usd 3' ;;
    # Sandbox: may write inside the repository, nothing else. "-" means the prompt comes from stdin.
    codex)  echo 'codex exec --sandbox workspace-write -' ;;
    # Cursor takes the prompt as an argument. --force runs every action without asking:
    # use a container or VM, or remove --force to allow file edits only.
    cursor) echo 'agent -p --force --output-format json "$(cat)"' ;;
    *) return 1 ;;
  esac
}
if [ -z "${AGENT_CMD:-}" ]; then
  if [ -z "${AGENT:-}" ]; then
    for c in claude codex agent; do
      if command -v "$c" >/dev/null 2>&1; then AGENT="$c"; break; fi
    done
    [ "${AGENT:-}" = agent ] && AGENT=cursor
  fi
  [ -n "${AGENT:-}" ] || die "no assistant found. Install Claude Code, Codex or the Cursor CLI, or set AGENT_CMD."
  AGENT_CMD="$(preset "$AGENT")" || die "unknown AGENT=$AGENT (use claude, codex or cursor, or set AGENT_CMD)"
  command -v "${AGENT_CMD%% *}" >/dev/null 2>&1 || die "AGENT=$AGENT, but '${AGENT_CMD%% *}' is not installed or not on PATH. Set AGENT in loop.conf to the assistant you use."
  echo "loop: assistant = $AGENT"
fi
REVIEW_AGENT_CMD="${REVIEW_AGENT_CMD:-$AGENT_CMD}"

[ -f "$PROMPT_FILE" ] || die "missing $PROMPT_FILE"
git config user.email >/dev/null 2>&1 || die "git has no identity. Run: git config --global user.name \"Your Name\" && git config --global user.email you@example.com"
BRANCH="$(git symbolic-ref --short -q HEAD || true)"
[ -n "$BRANCH" ] || die "not on a branch. Create one: git switch -c loop/<topic>"
if [ "$MODE" = build ] && [ "${ALLOW_MAIN:-0}" != 1 ]; then
  case "$BRANCH" in main|master) die "refusing to build on '$BRANCH'. Create a work branch: git switch -c loop/<topic>" ;; esac
fi

mkdir -p .loop/logs
GIT_DIR_PATH="$(git rev-parse --git-dir)"
if ! git check-ignore -q .loop 2>/dev/null; then
  mkdir -p "$GIT_DIR_PATH/info" && echo ".loop/" >> "$GIT_DIR_PATH/info/exclude"
fi
rm -f .loop/STOP .loop/commit_msg.txt
if [ -e .loop/NEEDS_APPROVAL ]; then
  echo "loop: a previous pass asked for approval:" >&2
  sed 's/^/  /' .loop/NEEDS_APPROVAL >&2
  echo "loop: answer it in the spec or the plan, delete .loop/NEEDS_APPROVAL, then run again." >&2
  exit 5
fi

count_tasks() {  # $1: ' ' for open tasks, 'xX' for done tasks
  [ -f "$PLAN" ] || { echo 0; return; }
  grep -c "^- \[[$1]\]" "$PLAN" || true
}

pass_cost() {  # dollars reported by the assistant for one pass, 0 if not reported
  local out="$1"
  if command -v jq >/dev/null 2>&1; then
    jq -r '.total_cost_usd // 0' "$out" 2>/dev/null || echo 0
  else
    python3 -c 'import json,sys
try: print(float(json.load(open(sys.argv[1])).get("total_cost_usd") or 0))
except Exception: print(0)' "$out" 2>/dev/null || echo 0
  fi
}

TIMEOUT_BIN=""
for t in timeout gtimeout; do
  if command -v "$t" >/dev/null 2>&1; then TIMEOUT_BIN="$t"; break; fi
done
[ -n "$TIMEOUT_BIN" ] || echo "loop: no 'timeout' command, so passes are not time-limited (macOS: brew install coreutils)"

spent=0; pass_status=0; pass_log=""
run_pass() {  # $1 prompt file, $2 log label, $3 command
  local log status
  log=".loop/logs/$(date +%Y%m%d-%H%M%S)-$2"
  if [ -n "$TIMEOUT_BIN" ]; then
    "$TIMEOUT_BIN" "$PASS_TIMEOUT" bash -c "$3" < "$1" > "$log.out" 2> "$log.err"; status=$?
    [ "$status" -ne 124 ] || echo "loop: pass timed out after ${PASS_TIMEOUT}s"
  else
    bash -c "$3" < "$1" > "$log.out" 2> "$log.err"; status=$?
  fi
  [ "$status" -eq 0 ] || echo "loop: assistant exited with code $status (see $log.err)"
  pass_status=$status; pass_log=$log
  spent=$(awk -v a="$spent" -v b="$(pass_cost "$log.out")" 'BEGIN { printf "%.2f", a + b }')
}

checkpoint() {  # commit whatever the pass left in the working tree
  git add -A || return 1
  git diff --cached --quiet && return 0
  git commit -q -m "$1"
}

stash_review_edits() {
  local status
  status="$(git status --porcelain)" || return 1
  if [ -n "$status" ]; then
    git stash push -q --include-untracked -m "loop: reviewer edits set aside (review $reviews)" || return 1
    echo "loop: reviewer edits set aside in git stash"
  fi
}

report_approval() {
  echo "loop: NEEDS APPROVAL. The pass stopped to ask:"
  sed 's/^/  /' .loop/NEEDS_APPROVAL
  echo "loop: answer it in the spec or the plan, delete .loop/NEEDS_APPROVAL, then run again."
  exit 5
}

if [ "$MODE" = build ]; then
  # Resolve the approved commit once. Keep this check independent of VERIFY_CMD.
  APPROVED_ACCEPTANCE="$(git rev-parse -q --verify 'refs/tags/acceptance^{commit}')" ||
    die "missing acceptance tag. Review and commit $ACCEPTANCE_DIR, then run: git tag -f acceptance"
  readonly APPROVED_ACCEPTANCE
  if ! git ls-tree -r "$APPROVED_ACCEPTANCE" -- "$ACCEPTANCE_DIR" |
    awk '/^100[0-9]+ blob / && !/\/\.(gitkeep|gitignore)"?$/ { found=1 } END { exit !found }'; then
    die "the acceptance tag must contain approved files in $ACCEPTANCE_DIR. Commit the tests and update the tag."
  fi
  check_acceptance || exit 1
  if [ "$(count_tasks ' ')" -eq 0 ] && [ "$(count_tasks xX)" -eq 0 ]; then
    die "$PLAN has no tasks. Run ./loop.sh plan first."
  fi
  if [ -n "$(git status --porcelain)" ]; then
    die "uncommitted changes. The loop commits after every pass, so start clean. After ./loop.sh plan, committing the plan is how you approve it: git add $PLAN && git commit -m \"Approve plan\""
  fi
fi

best=-1; stale=0; reviews=0
for ((pass = 1; pass <= MAX_PASSES; pass++)); do
  echo "loop: pass $pass/$MAX_PASSES ($MODE)"
  [ "$pass" -ne 1 ] || tree_before="$(git status --porcelain | cksum)"
  run_pass "$PROMPT_FILE" "$MODE-$pass" "$AGENT_CMD"
  if [ "$pass" -eq 1 ] && [ "$pass_status" -ne 0 ] && [ "$pass_status" -ne 124 ] \
     && [ "$(git status --porcelain | cksum)" = "$tree_before" ]; then
    { tail -n 3 "$pass_log.err"; tail -n 3 "$pass_log.out"; } 2>/dev/null | sed 's/^/  /' >&2
    die "the assistant failed before doing any work. Run its command by hand to check that it is installed, logged in and accepts these flags."
  fi

  if [ "$MODE" = plan ]; then
    open=$(count_tasks ' ')
    echo "loop: plan has $open open tasks, spent \$$spent"
    if [ "$open" -gt 0 ]; then
      echo "loop: PLANNED. Read $PLAN, edit it if needed, then approve it:"
      echo "      git add $PLAN && git commit -m \"Approve plan\""
      exit 0
    fi
  else
    # The loop's own check. The pass saying "Complete" counts for nothing.
    if { check_acceptance && bash -c "$VERIFY_CMD" && check_acceptance; } > .loop/last_verify.txt 2>&1; then
      ok=1
    else
      ok=0
    fi
    msg="$(head -n 1 .loop/commit_msg.txt 2>/dev/null || true)"; rm -f .loop/commit_msg.txt
    checkpoint "loop(build) pass $pass: ${msg:-no summary} [verify: $([ "$ok" -eq 1 ] && echo pass || echo FAIL)]" ||
      die "could not commit the build pass"
    done_n=$(count_tasks xX); open=$(count_tasks ' ')
    echo "loop: verify=$([ "$ok" -eq 1 ] && echo pass || echo FAIL) done=$done_n open=$open spent=\$$spent"

    if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi

    if [ "$ok" -eq 1 ] && [ "$open" -eq 0 ]; then
      # Review with fresh context before declaring success. The reviewer may only add tasks.
      if [ "$REVIEW_ENABLED" -eq 1 ]; then
        if [ "$reviews" -ge "$MAX_REVIEWS" ]; then
          echo "loop: BUDGET EXHAUSTED ($MAX_REVIEWS reviews); another review is required"
          exit 2
        fi
        if [ ! -f "$REVIEW_PROMPT" ]; then
          echo "loop: REVIEW FAILED: $REVIEW_PROMPT is missing" >&2
          exit 6
        fi
        reviews=$((reviews + 1))
        echo "loop: review $reviews/$MAX_REVIEWS (fresh context)"
        git diff "$APPROVED_ACCEPTANCE" HEAD > .loop/review.diff || die "could not prepare the review diff"
        run_pass "$REVIEW_PROMPT" "review-$reviews" "$REVIEW_AGENT_CMD"
        if [ "$pass_status" -ne 0 ] || [ ! -f "$PLAN" ]; then
          stash_review_edits || die "could not set aside failed reviewer edits"
          if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
          echo "loop: REVIEW FAILED: see $pass_log.err and $pass_log.out" >&2
          exit 6
        fi
        if ! git diff --quiet HEAD -- "$PLAN"; then
          git commit -q -m "loop(review) $reviews: findings" -- "$PLAN" || die "could not commit review findings"
        fi
        stash_review_edits || die "could not set aside reviewer edits"
        if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
        open=$(count_tasks ' ')
        [ "$open" -eq 0 ] || echo "loop: review added $open task(s), spent \$$spent"
      fi
      if [ "$open" -eq 0 ]; then
        check_acceptance >> .loop/last_verify.txt 2>&1 || die "approved acceptance tests failed the final check. Read .loop/last_verify.txt"
        echo "loop: PASSED"
        exit 0
      fi
    fi

    score=$((done_n * 2 + ok))   # a finished task, or a failing check fixed, is progress
    if [ "$score" -gt "$best" ]; then best=$score; stale=0; else stale=$((stale + 1)); fi
    if [ "$stale" -ge "$PATIENCE" ]; then
      echo "loop: NO PROGRESS for $PATIENCE passes. Read .loop/last_verify.txt and the last log."
      exit 3
    fi
  fi

  if awk -v s="$spent" -v m="$MAX_USD" 'BEGIN { exit !(s >= m) }'; then
    echo "loop: BUDGET EXHAUSTED (\$$spent of \$$MAX_USD)"; exit 2
  fi
  if [ -e .loop/STOP ]; then rm -f .loop/STOP; echo "loop: STOPPED by operator"; exit 4; fi
done
echo "loop: BUDGET EXHAUSTED ($MAX_PASSES passes)"
exit 2
