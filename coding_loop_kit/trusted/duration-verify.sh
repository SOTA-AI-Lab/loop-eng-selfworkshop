#!/usr/bin/env bash
# Reference verifier for the bundled duration example. Keep this executable and
# the approved SHA under maintainer control. Run untrusted candidate code in an
# isolated job without secrets or access to the verifier's publishing identity.
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "usage: duration-verify.sh REPO_ROOT CANDIDATE_SHA APPROVED_ACCEPTANCE_SHA" >&2
  exit 1
fi
repo="$1"; candidate="$2"; approved="$3"
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT

# Read the candidate implementation and the approved tests from different
# Git objects. Also keep test invocation independent of branch-owned config.
git -C "$repo" show "$candidate:duration.py" > "$scratch/duration.py"
git -C "$repo" show "$approved:tests/acceptance/test_duration.py" > "$scratch/test_duration.py"
printf '[pytest]\n' > "$scratch/pytest.ini"
cd "$scratch"
PYTEST_DISABLE_PLUGIN_AUTOLOAD=1 PYTEST_ADDOPTS= PYTEST_PLUGINS= PYTHONPATH= PYTHONNOUSERSITE=1 \
  python3 -m pytest -q -c pytest.ini test_duration.py
