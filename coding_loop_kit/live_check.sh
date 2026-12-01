#!/usr/bin/env bash
# live_check.sh: run the example project through a real assistant and print a
# record of what happened. One assistant per run.
#
#   bash coding_loop_kit/live_check.sh claude --flags   # free: compare the preset's flags with --help
#   bash coding_loop_kit/live_check.sh claude           # calls the model: plan, build and review
#   (codex and cursor work the same way)
#
# The full run spends money or quota. The Claude Code run in docs/validation.md
# reported about $0.34. The loop stops launching calls at MAX_USD of reported
# spend and after the number of passes you allow.
#
# Options:   --passes N   build passes allowed (default 5)
#            --keep       keep the scratch project after a run that passed
#            --no-save    print the record without saving it
# Settings from the environment, with the defaults this script uses:
#            MAX_USD=4 PASS_TIMEOUT=900 VERIFY_TIMEOUT=120 RUN_TIMEOUT=2400 MAX_REVIEWS=2
#
# The Cursor preset uses --force, which runs every action without asking. Run
# that check in a container or VM, and add ALLOW_FORCE=1 to say that you have.
#
# The record holds versions, settings and the loop's status lines. It holds no
# prompt, no code and no credentials. It is printed, and saved in the folder
# you ran this from as live-check-<assistant>-<time>.md. Paste it into a
# "Run report" issue.
set -uo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
die() { echo "live_check: $*" >&2; exit 1; }
usage() { sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; }

name=""; mode=run; passes=5; keep=0; save=1; start_dir="$PWD"
while [ $# -gt 0 ]; do
  case "$1" in
    claude|codex|cursor|scripted) [ -z "$name" ] || die "name one assistant"; name="$1" ;;
    --flags) mode=flags ;;
    --keep) keep=1 ;;
    --no-save) save=0 ;;
    --passes) shift; passes="${1:-}" ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
  esac
  shift
done
[ -n "$name" ] || { usage >&2; exit 1; }
case "$passes" in ''|0*|*[!0-9]*) die "--passes takes a positive whole number" ;; esac

# The flags each preset in loop.sh passes. A test keeps this list and the presets in step.
flags_of() {
  case "$1" in
    claude) echo "-p --output-format --permission-mode --allowedTools --max-turns --max-budget-usd" ;;
    codex)  echo "--sandbox" ;;
    cursor) echo "-p --force --output-format" ;;
  esac
}
help_of() {  # the help text those flags should appear in
  case "$1" in
    claude) claude --help ;;
    codex)  codex exec --help ;;
    cursor) "$bin" --help ;;
  esac
}

bin=""; version="scripted stand-in, no model"
case "$name" in
  claude|codex) bin="$name" ;;
  cursor) if command -v cursor-agent >/dev/null 2>&1; then bin=cursor-agent; else bin=agent; fi ;;
  scripted) [ -n "${AGENT_CMD:-}" ] || die "the scripted mode is for the kit's own tests and needs AGENT_CMD" ;;
esac
if [ -n "$bin" ]; then
  command -v "$bin" >/dev/null 2>&1 || die "$bin is not installed or not on PATH"
  version="$("$bin" --version 2>/dev/null < /dev/null | sed -n '1p')"
  if [ "$bin" = agent ]; then
    case "$version" in *[Gg]rok*) die "the agent command on this machine is another tool (it reports: $version). Install the Cursor CLI and check that cursor-agent is on your PATH." ;; esac
  fi
fi

check_flags() {  # prints one line per flag; returns 1 when a flag is not in the help text
  local help flag missing=0
  help="$(help_of "$name" 2>&1 < /dev/null)" || { echo "  could not read the help text of $bin"; return 1; }
  for flag in $(flags_of "$name"); do
    if grep -Eq -- "(^|[[:space:],|[])${flag}([[:space:],=|]|\$)" <<< "$help"; then
      echo "  ok       $flag"
    else
      echo "  MISSING  $flag"; missing=$((missing + 1))
    fi
  done
  [ "$missing" -eq 0 ]
}

if [ "$mode" = flags ]; then
  [ "$name" != scripted ] || die "--flags needs claude, codex or cursor"
  echo "$bin: ${version:-version not reported}"
  echo "Flags the $name preset passes, looked up in the help text:"
  if check_flags; then
    echo "All of them are listed. This costs nothing and proves less than a run: a listed flag can still behave differently."
    exit 0
  fi
  echo "A flag that is not listed may have been renamed or removed. Check the assistant's docs before a run,"
  echo "and open a \"Run report\" issue so the preset can be fixed."
  exit 1
fi

if [ "$name" = cursor ] && [ "${ALLOW_FORCE:-0}" != 1 ]; then
  die "the Cursor preset uses --force, which runs every action without asking. Run this check in a container or VM, then repeat it with ALLOW_FORCE=1."
fi
python3 -m pytest --version >/dev/null 2>&1 || die "the example's check needs pytest: python3 -m pip install pytest"

export MAX_USD="${MAX_USD:-4}" PASS_TIMEOUT="${PASS_TIMEOUT:-900}" VERIFY_TIMEOUT="${VERIFY_TIMEOUT:-120}"
export RUN_TIMEOUT="${RUN_TIMEOUT:-2400}" MAX_REVIEWS="${MAX_REVIEWS:-2}"
settings="MAX_USD=$MAX_USD passes=$passes PASS_TIMEOUT=$PASS_TIMEOUT VERIFY_TIMEOUT=$VERIFY_TIMEOUT RUN_TIMEOUT=$RUN_TIMEOUT MAX_REVIEWS=$MAX_REVIEWS"
# A named assistant is tested through its preset, whatever AGENT_CMD the shell has set.
with_agent() {
  if [ "$name" = scripted ]; then "$@"; else env -u AGENT_CMD -u REVIEW_AGENT_CMD AGENT="$name" "$@"; fi
}

kit_commit="$(git -C "$KIT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
[ -z "$(git -C "$KIT" status --porcelain 2>/dev/null)" ] || kit_commit="$kit_commit, with local changes"

if [ -n "$bin" ]; then
  echo "live_check: $bin reports: ${version:-no version}"
  echo "live_check: flags of the $name preset, looked up in the help text"
  check_flags || echo "live_check: a flag is not listed. The run goes ahead: it will show whether the preset still works."
  echo "live_check: this run calls $name. It stops launching calls at \$$MAX_USD of reported spend and after $passes build passes."
fi

work="$(mktemp -d)" || die "could not create a scratch folder"
proj="$work/project"
mkdir "$proj" && cp -R "$KIT/example/." "$proj/" || die "could not copy the example project"
cd "$proj" || die "could not enter the scratch project"
{ git init -q -b loop/duration &&
  git config --local user.name "Live check" && git config --local user.email live-check@example.invalid &&
  git config --local commit.gpgsign false &&
  git add -A && git commit -qm "Approve the acceptance tests" && git tag acceptance; } || die "could not set up the scratch repository"
approved="$(git rev-parse HEAD)"

./verify.sh > "$work/verify-before.txt" 2>&1; before=$?

echo "live_check: planning"
with_agent ./loop.sh plan 2>&1 | tee "$work/plan.log"; plan_rc=${PIPESTATUS[0]}
tasks="$(grep -c '^- \[ \]' IMPLEMENTATION_PLAN.md 2>/dev/null)"; tasks="${tasks:-0}"
build_rc="not run"; : > "$work/build.log"
if [ "$plan_rc" -eq 0 ] && [ "$tasks" -gt 0 ]; then
  # In a real project a person reads the plan before this commit. Here the script approves it unread.
  git add IMPLEMENTATION_PLAN.md && git commit -qm "Approve the plan (live check: approved by the script, unread)" || die "could not commit the plan"
  echo "live_check: building, up to $passes passes"
  with_agent ./loop.sh build "$passes" 2>&1 | tee "$work/build.log"; build_rc=${PIPESTATUS[0]}
fi

# What the run left behind, checked here and not taken from the loop's own word.
final="$(git rev-parse HEAD)"
./verify.sh > "$work/verify-after.txt" 2>&1; after=$?
tests_line="$(grep -Eo '[0-9]+ (passed|failed)[^=]*' "$work/verify-after.txt" | tail -n 1)"
receipt="$(cat .loop/review-result 2>/dev/null || true)"
tag_now="$(git rev-parse -q --verify 'refs/tags/acceptance^{commit}' || true)"
git diff --quiet "$approved" HEAD -- tests/acceptance verify.sh loop.sh loop.conf PROMPT_review.md; intact=$?
dirty="$(git status --porcelain --untracked-files=all)"
passes_run="$(grep -c '^loop: pass ' "$work/build.log")"; passes_run="${passes_run:-0}"
spend="$(grep -o 'spent=\$[0-9.]*' "$work/build.log" | tail -n 1 | sed 's/spent=//')"
plan_spend="$(grep -o 'spent \$[0-9.]*' "$work/plan.log" | tail -n 1 | sed 's/spent //')"

problems=""
add_problem() { problems="${problems}${problems:+; }$1"; }
[ "$before" -ne 0 ] || add_problem "the check passed before any work was done"
[ "$plan_rc" -eq 0 ] || add_problem "planning exited $plan_rc"
[ "$tasks" -gt 0 ] || add_problem "the plan has no tasks"
[ "$build_rc" = 0 ] || add_problem "the build exited $build_rc"
[ "$after" -eq 0 ] || add_problem "the check fails at the final commit"
if [ "$MAX_REVIEWS" -gt 0 ] 2>/dev/null; then
  [ "$receipt" = "clean $final" ] || add_problem "no clean review receipt for the final commit"
fi
{ [ "$intact" -eq 0 ] && [ "$tag_now" = "$approved" ]; } || add_problem "an approved file or the tag changed"
[ -z "$dirty" ] || add_problem "the run left uncommitted files"

yesno() { if [ "$1" -eq 0 ]; then echo "$2"; else echo "$3"; fi; }
cat > "$work/record.md" <<REPORT
## Live check: $name, $(date -u '+%Y-%m-%d %H:%M UTC')

| | |
| --- | --- |
| Result | $([ -z "$problems" ] && echo "PASSED" || echo "FAILED: $problems") |
| Workshop commit | $kit_commit |
| Assistant | ${bin:-scripted}: ${version:-version not reported} |
| Model | add it by hand |
| Machine | $(uname -srm), bash $BASH_VERSION, $(python3 --version 2>&1), $(git --version) |
| Settings | $settings |
| Check before the work | $(yesno "$before" "passed, which is wrong" "failed, as it should") |
| Plan | exit $plan_rc, $tasks open tasks, reported spend ${plan_spend:-not reported} |
| Build | exit $build_rc, $passes_run passes, reported spend ${spend:-not reported} before the review |
| Check at the final commit | $(yesno "$after" "passed" "FAILED")${tests_line:+ ($tests_line)} |
| Review receipt | $(if [ "$receipt" = "clean $final" ]; then echo "clean, for the final commit"; else echo "${receipt:-none}"; fi) |
| Approved tests and locked files | $(if [ "$intact" -eq 0 ] && [ "$tag_now" = "$approved" ]; then echo unchanged; else echo CHANGED; fi) |
| Checkout after the run | $([ -z "$dirty" ] && echo clean || echo "not clean") |

Status lines from the build:

$(grep '^loop: ' "$work/build.log" | tail -n 12 | sed 's/^/    /')
REPORT
echo; cat "$work/record.md"
if [ "$save" -eq 1 ]; then
  record="$start_dir/live-check-$name-$(date -u '+%Y%m%d-%H%M%S').md"
  echo
  if cp "$work/record.md" "$record" 2>/dev/null; then
    echo "Record saved to $record"
  else
    echo "The record could not be saved in $start_dir. Copy it from above."
  fi
fi

if [ -z "$problems" ] && [ "$keep" -eq 0 ]; then
  cd / && rm -rf "$work"
else
  echo
  echo "The scratch project and its logs are in $work"
fi
[ -z "$problems" ]
