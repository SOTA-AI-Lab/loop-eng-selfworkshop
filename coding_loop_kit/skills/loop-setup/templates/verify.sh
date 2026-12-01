#!/usr/bin/env bash
# verify.sh: the loop's own check. Exit 0 only when the work is acceptable.
# The agent may run it and must never edit it: the loop rejects a pass that changes it.
# It must leave the checkout as it found it. Send reports and caches to ignored paths.
set -uo pipefail
fail=0
run() { echo "\$ $*"; "$@" || fail=1; }

# 1. Acceptance tests must be exactly as a human approved them.
#    Their folder is ACCEPTANCE_DIR in loop.conf (default: tests/acceptance).
#    After writing them, commit and run:  git tag -f acceptance
if [ -z "${ACCEPTANCE_DIR:-}" ] && [ -f loop.conf ]; then . ./loop.conf; fi
ACCEPTANCE_DIR="${ACCEPTANCE_DIR:-tests/acceptance}"
ref="$(git rev-parse -q --verify 'refs/tags/acceptance^{commit}' || true)"
if [ -n "$ref" ]; then
  if [ ! -d "$ACCEPTANCE_DIR" ] ||
     ! git diff --quiet "$ref" -- "$ACCEPTANCE_DIR" ||
     ! status="$(git status --porcelain --untracked-files=all -- "$ACCEPTANCE_DIR")" ||
     [ -n "$status" ]; then
    echo "FAIL: $ACCEPTANCE_DIR is missing or changed since $ref. Restore it with: git checkout $ref -- $ACCEPTANCE_DIR"
    fail=1
  fi
fi

# 2. Project checks: fastest first. Use the same commands as AGENTS.md.
echo "verify.sh is not configured: replace this line with your test, lint and typecheck commands"; fail=1
# run npm test
# run npm run lint
# run npx tsc --noEmit

exit $fail
