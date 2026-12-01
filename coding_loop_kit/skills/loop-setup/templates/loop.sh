#!/usr/bin/env bash
# loop.sh: run a coding assistant in a loop, one fresh session per pass, until
# the work passes the loop's own check, the budget runs out, progress stops,
# or a pass asks for a human.
#
#   ./loop.sh plan [N]    write or refresh IMPLEMENTATION_PLAN.md (default N=1)
#   ./loop.sh build [N]   work through the plan, one task per pass (default N=10)
#
# What the loop does that a prompt cannot:
#   - commits each pass to the current work branch; passes never commit or push
#   - verifies the actual committed candidate; a pass saying "done" counts for nothing
#   - requires a fresh-context review result naming that candidate before success
#   - rejects a pass that edits the files that decide "done": the acceptance
#     tests, verify.sh, loop.sh, loop.conf and the review prompt
#   - stops with a reason you can act on (exit codes below)
#
# Exit codes
#   0  passed (build: approved tests intact, verify passes, no open tasks,
#              and review passed if enabled)
#   2  budget exhausted (passes, reviews, time or reported spend)
#   3  no progress for PATIENCE passes
#   4  stopped by operator (touch .loop/STOP to stop after the current pass)
#   5  needs approval (a pass wrote its question to .loop/NEEDS_APPROVAL)
#   6  review failed (see the review logs)
#   1  setup error (this includes a check that changes the checkout)
#
# Settings: environment variables, or loop.conf in the repository root
#   AGENT             claude | codex | cursor (default: the first one installed)
#   AGENT_CMD         full command for one pass; reads the prompt on stdin (overrides AGENT)
#   REVIEW_AGENT_CMD  command for the review pass (default: same as AGENT_CMD)
#   VERIFY_CMD        the loop's own check (default ./verify.sh)
#   ACCEPTANCE_DIR    folder of the tests a human approves (default
#                     tests/acceptance). Trusted mode reads it from the
#                     environment only.
#   LOCKED_PATHS      more files to lock at the approved commit, separated by
#                     spaces: the project files your checks depend on
#   TRUSTED_VERIFY    maintainer-controlled executable outside the checkout (environment only)
#   TRUSTED_ACCEPTANCE_SHA  full independently approved commit ID (environment only)
#   PATIENCE          passes allowed without progress (default 3)
#   MAX_USD           stop launching passes at this reported spend (default 20)
#   MAX_REVIEWS       review passes per run (default 2; 0 turns review off)
#   PASS_TIMEOUT      seconds one assistant pass may run (default 1800)
#   VERIFY_TIMEOUT    seconds one verifier may run (default 300)
#   RUN_TIMEOUT       seconds available for the run (default 3600)
#   ALLOW_MAIN=1      allow running on main or master (not recommended)
# The whole script is one block, so bash reads all of it before it runs any of
# it. A pass that edits this file cannot change the loop that is already running.
{
set -uo pipefail
started=$SECONDS

MODE="${1:-build}"
case "$MODE" in
  plan)  DEFAULT_PASSES=1 ;;
  build) DEFAULT_PASSES=10 ;;
  *) echo "usage: $0 plan|build [max_passes]" >&2; exit 1 ;;
esac

die() { echo "loop: $*" >&2; exit 1; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "run this inside a git repository"
TRUSTED_VERIFY="${TRUSTED_VERIFY:-}"
TRUSTED_ACCEPTANCE_SHA="${TRUSTED_ACCEPTANCE_SHA:-}"
TRUSTED_MODE=0
if [ -n "$TRUSTED_VERIFY" ] || [ -n "$TRUSTED_ACCEPTANCE_SHA" ]; then
  TRUSTED_MODE=1
elif [ -f loop.conf ]; then
  # shellcheck disable=SC1091
  . ./loop.conf
fi

MAX_PASSES="${2:-$DEFAULT_PASSES}"
PATIENCE="${PATIENCE:-3}"
MAX_USD="${MAX_USD:-20}"
MAX_REVIEWS="${MAX_REVIEWS:-2}"
PASS_TIMEOUT="${PASS_TIMEOUT:-1800}"
VERIFY_TIMEOUT="${VERIFY_TIMEOUT:-300}"
RUN_TIMEOUT="${RUN_TIMEOUT:-3600}"
VERIFY_CMD="${VERIFY_CMD:-./verify.sh}"
PLAN="IMPLEMENTATION_PLAN.md"
PROMPT_FILE="PROMPT_${MODE}.md"
ACCEPTANCE_DIR="${ACCEPTANCE_DIR:-tests/acceptance}"
ACCEPTANCE_DIR="${ACCEPTANCE_DIR%/}"
case "/$ACCEPTANCE_DIR/" in
  //*|*/../*|*/./*|/-*) die "ACCEPTANCE_DIR must be a folder inside the repository, written from its root (for example tests/acceptance)" ;;
esac
export ACCEPTANCE_DIR   # the check reads the same folder the loop guards
REVIEW_PROMPT="PROMPT_review.md"
REVIEW_CANDIDATE=".loop/review-candidate"
REVIEW_RESULT=".loop/review-result"
REVIEW_ENABLED=0
if ! [ "$MAX_REVIEWS" -ge 0 ] 2>/dev/null; then
  die "MAX_REVIEWS must be a nonnegative integer"
fi
for setting in PASS_TIMEOUT VERIFY_TIMEOUT RUN_TIMEOUT; do
  case "${!setting}" in
    ''|0*|*[!0-9]*) die "$setting must be a positive integer in seconds" ;;
  esac
  [ "${!setting}" -gt 0 ] 2>/dev/null || die "$setting is too large"
done
if ! [[ "$MAX_USD" =~ ^([0-9]+([.][0-9]*)?|[.][0-9]+)$ ]]; then
  die "MAX_USD must be a nonnegative number"
fi
if [ "$MAX_REVIEWS" -gt 0 ] && { [ "$TRUSTED_MODE" -eq 1 ] || [ -f "$REVIEW_PROMPT" ]; }; then
  REVIEW_ENABLED=1
fi

# Files that decide what "done" means. In the default mode they must match the
# approved commit, like the acceptance tests. Trusted mode takes them from
# outside the checkout, so it does not need this.
LOCKED=(verify.sh loop.sh loop.conf "$REVIEW_PROMPT")
set -f
for locked_path in ${LOCKED_PATHS:-}; do LOCKED+=("$locked_path"); done
set +f

check_locked() {
  [ "$TRUSTED_MODE" -eq 0 ] || return 0
  local committed uncommitted changed
  committed="$(git diff --name-only "$APPROVED_ACCEPTANCE" HEAD -- "${LOCKED[@]}")" || return 1
  uncommitted="$(git status --porcelain --untracked-files=all -- "${LOCKED[@]}")" || return 1
  changed="$(printf '%s\n%s\n' "$committed" "$(printf '%s\n' "$uncommitted" | sed 's/^...//')" | sed '/^$/d' | sort -u | tr '\n' ' ')"
  if [ -n "$changed" ]; then
    echo "FAIL: locked files changed since the approved commit: $changed"
    echo "      A pass must not edit them. Restore one with: git checkout $APPROVED_ACCEPTANCE -- <file>"
    echo "      If the change is yours, approve it before a build: commit it, then git tag -f acceptance"
    return 1
  fi
}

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
  check_locked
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
    cursor) echo "$CURSOR_BIN"' -p --force --output-format json "$(cat)"' ;;
    *) return 1 ;;
  esac
}
# Cursor's CLI installs as cursor-agent and as agent. Another assistant also
# installs a command called agent, so prefer the name that cannot be mistaken,
# and ask an "agent" command what it is before using it.
CURSOR_BIN=""; other_note=""
find_cursor() {
  local version
  if command -v cursor-agent >/dev/null 2>&1; then CURSOR_BIN=cursor-agent; return 0; fi
  command -v agent >/dev/null 2>&1 || return 0
  version="$(agent --version 2>/dev/null < /dev/null | sed -n '1p' || true)"
  case "$version" in
    *[Gg]rok*) other_note=" The agent command on this machine is another tool (it reports: $version)." ;;
    *) CURSOR_BIN=agent ;;
  esac
}
if [ -z "${AGENT_CMD:-}" ]; then
  if [ -z "${AGENT:-}" ]; then
    for c in claude codex; do
      if command -v "$c" >/dev/null 2>&1; then AGENT="$c"; break; fi
    done
    if [ -z "${AGENT:-}" ]; then
      find_cursor
      [ -z "$CURSOR_BIN" ] || AGENT=cursor
    fi
  elif [ "$AGENT" = cursor ]; then
    find_cursor
  fi
  [ -n "${AGENT:-}" ] || die "no assistant found. Install Claude Code, Codex or the Cursor CLI, or set AGENT_CMD.$other_note"
  if [ "$AGENT" = cursor ] && [ -z "$CURSOR_BIN" ]; then
    die "AGENT=cursor, but the Cursor CLI was not found.$other_note Install it, check that cursor-agent is on your PATH, or set AGENT_CMD."
  fi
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
if ! git check-ignore -q .loop 2>/dev/null; then
  exclude_file="$(git rev-parse --git-path info/exclude)" || die "could not locate the Git exclude file"
  mkdir -p "$(dirname "$exclude_file")" && echo ".loop/" >> "$exclude_file" ||
    die "could not ignore the loop runtime directory"
fi
rm -f .loop/commit_msg.txt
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
    python3 -I -c 'import json,sys
try: print(float(json.load(open(sys.argv[1])).get("total_cost_usd") or 0))
except Exception: print(0)' "$out" 2>/dev/null || echo 0
  fi
}

command -v python3 >/dev/null 2>&1 || die "python3 is required to bound assistant and verifier commands"

run_timed() {  # $1 phase limit in seconds, then command and arguments
  local limit="$1" remaining=$((RUN_TIMEOUT - (SECONDS - started))) status
  shift
  [ "$remaining" -gt 0 ] || return 124
  if [ "$remaining" -lt "$limit" ]; then limit="$remaining"; fi
  python3 -I -c '
import os
import signal
import subprocess
import sys

process = subprocess.Popen(sys.argv[2:], start_new_session=True)
try:
    status = process.wait(timeout=int(sys.argv[1]))
except (subprocess.TimeoutExpired, KeyboardInterrupt) as error:
    try:
        os.killpg(process.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    process.wait()
    sys.exit(124 if isinstance(error, subprocess.TimeoutExpired) else 130)
sys.exit(status if status >= 0 else 128 - status)
' "$limit" "$@"
  status=$?
  [ "$status" -ne 130 ] || exit 130
  return "$status"
}

check_stop_deadline() {
  if [ -e .loop/STOP ]; then rm -f .loop/STOP; echo "loop: STOPPED by operator"; exit 4; fi
  if [ "$((SECONDS - started))" -ge "$RUN_TIMEOUT" ]; then
    echo "loop: BUDGET EXHAUSTED (${RUN_TIMEOUT}s run deadline)"
    exit 2
  fi
}

check_before_pass() {
  check_stop_deadline
  if awk -v s="$spent" -v m="$MAX_USD" 'BEGIN { exit !(s >= m) }'; then
    echo "loop: BUDGET EXHAUSTED (\$$spent_display of \$$MAX_USD)"
    exit 2
  fi
}

spent=0; spent_display=0.00; pass_status=0; pass_log=""
run_pass() {  # $1 prompt file, $2 log label, $3 command
  local log status
  log=".loop/logs/$(date +%Y%m%d-%H%M%S)-$2"
  run_timed "$PASS_TIMEOUT" bash -c "$3" < "$1" > "$log.out" 2> "$log.err"; status=$?
  [ "$status" -ne 124 ] || echo "loop: pass timed out after ${PASS_TIMEOUT}s or the run deadline"
  [ "$status" -eq 0 ] || echo "loop: assistant exited with code $status (see $log.err)"
  pass_status=$status; pass_log=$log
  spent=$(awk -v a="$spent" -v b="$(pass_cost "$log.out")" 'BEGIN { printf "%.10g", a + b }')
  printf -v spent_display '%.2f' "$spent"
}

checkpoint() {  # commit whatever the pass left in the working tree
  git add -A || return 1
  git diff --cached --quiet && return 0
  git commit -q -m "$1"
}

check_candidate() {  # require the exact checked commit and clean tracked work
  local current status
  current="$(git rev-parse --verify HEAD)" || return 1
  status="$(git status --porcelain --untracked-files=all)" || return 1
  if [ "$current" != "$1" ] || [ -n "$status" ]; then
    echo "FAIL: expected a clean checkout of candidate $1. See git status and git log."
    return 1
  fi
  check_acceptance
}

verify_left=""
verify_candidate() {
  local candidate="$1" status
  verify_left=""
  printf 'candidate %s\n' "$candidate"
  check_candidate "$candidate" || return 1
  if [ "$TRUSTED_MODE" -eq 1 ]; then
    run_timed "$VERIFY_TIMEOUT" "$TRUSTED_VERIFY" "$REPO_ROOT" "$candidate" "$APPROVED_ACCEPTANCE"
  else
    run_timed "$VERIFY_TIMEOUT" bash -c "$VERIFY_CMD"
  fi
  status=$?
  if [ "$status" -eq 124 ]; then
    echo "FAIL: verifier timed out (limit ${VERIFY_TIMEOUT}s, bounded by the run deadline)."
    return "$status"
  fi
  # The check ran on a clean checkout of the candidate. Whatever differs now, the check did.
  verify_left="$(git status --porcelain --untracked-files=all 2>/dev/null | sed -n '1,10p')"
  if [ -n "$verify_left" ]; then
    echo "FAIL: the check changed the checkout:"
    printf '%s\n' "$verify_left" | sed 's/^/  /'
    return 1
  fi
  [ "$status" -eq 0 ] || return "$status"
  check_candidate "$candidate"
}

review_added_findings() {  # all plan changes must be new review tasks
  git diff --no-color --no-ext-diff "$1" -- "$PLAN" | awk '
    /^@@ / { hunk = 1; next }
    hunk && /^-/ { invalid = 1 }
    hunk && /^\+/ {
      if ($0 ~ /^\+- \[ \] review: [^[:space:]]/) findings++
      else invalid = 1
    }
    END { exit !(findings > 0 && !invalid) }
  '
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
  if [ "$TRUSTED_MODE" -eq 1 ]; then
    [ "$TRUSTED_ACCEPTANCE_SHA" = "$APPROVED_ACCEPTANCE" ] || die "the acceptance tag does not match TRUSTED_ACCEPTANCE_SHA"
    [[ "$TRUSTED_VERIFY" == /* ]] || die "TRUSTED_VERIFY must be an absolute executable path outside the checkout"
    REPO_ROOT="$(git rev-parse --show-toplevel)" || die "could not resolve checkout root"
    REPO_ROOT="$(cd "$REPO_ROOT" && pwd -P)" || die "could not canonicalize checkout root"
    TRUSTED_VERIFY="$(python3 -I -c '
from pathlib import Path
import sys

path = Path(sys.argv[1]).resolve(strict=True)
if any(parent.samefile(sys.argv[2]) for parent in path.parents):
    sys.exit("TRUSTED_VERIFY must be outside the checkout")
print(path)
' "$TRUSTED_VERIFY" "$REPO_ROOT")" ||
      die "could not resolve TRUSTED_VERIFY"
    [ -f "$TRUSTED_VERIFY" ] && [ -x "$TRUSTED_VERIFY" ] || die "TRUSTED_VERIFY is not executable"
    echo "loop: using trusted verifier $TRUSTED_VERIFY for approved tests at $APPROVED_ACCEPTANCE"
    if [ "$REVIEW_ENABLED" -eq 1 ]; then
      # Capture the approved blob before any agent can edit the checkout.
      TRUSTED_REVIEW_TEXT="$(GIT_NO_REPLACE_OBJECTS=1 git cat-file blob "$APPROVED_ACCEPTANCE:$REVIEW_PROMPT" 2>/dev/null)" ||
        die "trusted review requires $REVIEW_PROMPT at the approved commit"
      [[ "$TRUSTED_REVIEW_TEXT" =~ [^[:space:]] ]] || die "the approved $REVIEW_PROMPT is empty"
      readonly TRUSTED_REVIEW_TEXT
    fi
  fi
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
  [ "$pass" -ne 1 ] || tree_before="$(git status --porcelain | cksum)"
  check_before_pass
  echo "loop: pass $pass/$MAX_PASSES ($MODE)"
  run_pass "$PROMPT_FILE" "$MODE-$pass" "$AGENT_CMD"
  if [ "$pass" -eq 1 ] && [ "$pass_status" -ne 0 ] && [ "$pass_status" -ne 124 ] \
     && [ ! -e .loop/NEEDS_APPROVAL ] && [ "$(git status --porcelain | cksum)" = "$tree_before" ]; then
    { tail -n 3 "$pass_log.err"; tail -n 3 "$pass_log.out"; } 2>/dev/null | sed 's/^/  /' >&2
    die "the assistant failed before doing any work. Run its command by hand to check that it is installed, logged in and accepts these flags."
  fi

  if [ "$MODE" = plan ]; then
    if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
    check_stop_deadline
    open=$(count_tasks ' ')
    echo "loop: plan has $open open tasks, spent \$$spent_display"
    if [ "$open" -gt 0 ]; then
      echo "loop: PLANNED. Read $PLAN, edit it if needed, then approve it:"
      echo "      git add $PLAN && git commit -m \"Approve plan\""
      exit 0
    fi
  else
    # Verify the checkpoint after Git hooks have run, before reviewing that SHA.
    msg="$(head -n 1 .loop/commit_msg.txt 2>/dev/null || true)"; rm -f .loop/commit_msg.txt
    checkpoint "loop(build) pass $pass: ${msg:-no summary}" || die "could not commit the build pass"
    if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
    check_stop_deadline
    candidate="$(git rev-parse --verify HEAD)" || die "could not read the committed candidate"
    verify_candidate "$candidate" > .loop/last_verify.txt 2>&1
    verify_status=$?
    if [ "$verify_status" -eq 124 ]; then
      echo "loop: BUDGET EXHAUSTED (verification timed out); read .loop/last_verify.txt"
      exit 2
    fi
    if [ -n "$verify_left" ]; then
      # Stop now: the next pass would commit these files, and no pass can fix a check.
      echo "loop: SETUP ERROR: the check left changes that git does not ignore:" >&2
      printf '%s\n' "$verify_left" | sed 's/^/  /' >&2
      echo "loop: a check must leave the checkout as it found it. Add its output to .gitignore or write it outside the repository, commit that, and run again." >&2
      exit 1
    fi
    if [ "$verify_status" -eq 0 ]; then ok=1; else ok=0; fi
    done_n=$(count_tasks xX); open=$(count_tasks ' ')
    echo "loop: verify=$([ "$ok" -eq 1 ] && echo pass || echo FAIL) done=$done_n open=$open spent=\$$spent_display"

    if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
    check_stop_deadline

    if [ "$ok" -eq 1 ] && [ "$open" -eq 0 ]; then
      # Review with fresh context before declaring success. The reviewer may only add tasks.
      if [ "$REVIEW_ENABLED" -eq 1 ]; then
        check_before_pass
        if [ "$reviews" -ge "$MAX_REVIEWS" ]; then
          echo "loop: BUDGET EXHAUSTED ($MAX_REVIEWS reviews); another review is required"
          exit 2
        fi
        if [ "$TRUSTED_MODE" -eq 0 ] && [ ! -f "$REVIEW_PROMPT" ]; then
          echo "loop: REVIEW FAILED: $REVIEW_PROMPT is missing" >&2
          exit 6
        fi
        reviews=$((reviews + 1))
        echo "loop: review $reviews/$MAX_REVIEWS (fresh context)"
        git diff "$APPROVED_ACCEPTANCE" "$candidate" > .loop/review.diff || die "could not prepare the review diff"
        printf '%s\n' "$candidate" > "$REVIEW_CANDIDATE" || die "could not write the review candidate"
        rm -f "$REVIEW_RESULT" || die "could not clear the previous review result"
        check_before_pass
        if [ "$TRUSTED_MODE" -eq 1 ]; then
          run_pass <(printf '%s\n' "$TRUSTED_REVIEW_TEXT") "review-$reviews" "$REVIEW_AGENT_CMD"
        else
          run_pass "$REVIEW_PROMPT" "review-$reviews" "$REVIEW_AGENT_CMD"
        fi
        review_status=""
        if [ "$pass_status" -eq 0 ] && [ -f "$REVIEW_RESULT" ] && [ ! -L "$REVIEW_RESULT" ] &&
           [ "$(git rev-parse --verify HEAD)" = "$candidate" ] && [ -f "$PLAN" ]; then
          if printf 'clean %s\n' "$candidate" | cmp -s - "$REVIEW_RESULT" && git diff --quiet "$candidate" -- "$PLAN"; then
            review_status=clean
          elif printf 'findings %s\n' "$candidate" | cmp -s - "$REVIEW_RESULT" && review_added_findings "$candidate"; then
            review_status=findings
          fi
        fi
        if [ -z "$review_status" ] || [ -e .loop/NEEDS_APPROVAL ]; then
          stash_review_edits || die "could not set aside failed reviewer edits"
          if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
          echo "loop: REVIEW FAILED: missing or invalid review result for $candidate; see $pass_log.err and $pass_log.out" >&2
          exit 6
        fi
        if [ "$review_status" = findings ]; then
          git commit -q -m "loop(review) $reviews: findings" -- "$PLAN" || die "could not commit review findings"
        fi
        stash_review_edits || die "could not set aside reviewer edits"
        if [ -e .loop/NEEDS_APPROVAL ]; then report_approval; fi
        open=$(count_tasks ' ')
        if [ "$review_status" = findings ]; then
          [ "$open" -gt 0 ] || die "review findings were not retained in the committed plan"
          echo "loop: review added $open task(s), spent \$$spent_display"
        fi
      fi
      if [ "$open" -eq 0 ]; then
        check_stop_deadline
        check_candidate "$candidate" >> .loop/last_verify.txt 2>&1 || die "verified candidate failed the final check. Read .loop/last_verify.txt"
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

  check_before_pass
done
echo "loop: BUDGET EXHAUSTED ($MAX_PASSES passes)"
exit 2
}
