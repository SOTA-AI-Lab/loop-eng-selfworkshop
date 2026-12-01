#!/usr/bin/env bash
set -euo pipefail

example_dir="$(cd "$(dirname "$0")" && pwd)"
kit_dir="$(dirname "$example_dir")"
bash "$kit_dir/../check_setup.sh" --scripted

demo="$(mktemp -d)"
project="$demo/project"
echo "Example repository: $project"
mkdir "$project"
cp -R "$example_dir/fixture/." "$project/"
cp "$example_dir/scripted_agent.sh" "$demo/"
cd "$project"
git init -q -b loop/field-visit
git config --local user.name 'Workshop Demo'
git config --local user.email workshop-demo@example.invalid
git config --local commit.gpgsign false
git config --local tag.gpgsign false
git config --local core.hooksPath /dev/null
bash "$kit_dir/add-to-repo.sh" > /dev/null
git add -A
git commit -qm 'Approve the field-visit acceptance tests'
git tag acceptance

echo 'Initial check (two cases should fail):'
if ./verify.sh; then
  echo 'Expected the incomplete rules to fail verification.' >&2
  exit 1
fi

AGENT_CMD='bash ../scripted_agent.sh plan' ./loop.sh plan
cat IMPLEMENTATION_PLAN.md
git add IMPLEMENTATION_PLAN.md
git commit -qm 'Approve plan'

AGENT_CMD='bash ../scripted_agent.sh build' \
  VERIFY_CMD=./verify.sh TRUSTED_VERIFY= TRUSTED_ACCEPTANCE_SHA= MAX_REVIEWS=2 \
  REVIEW_AGENT_CMD='bash ../scripted_agent.sh review' ./loop.sh build 3

cat .loop/last_verify.txt
git diff --exit-code acceptance HEAD -- tests/acceptance/
git log -3 --oneline
