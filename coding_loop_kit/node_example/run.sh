#!/usr/bin/env bash
# The loop on a Node project, with a scripted assistant: no account, model or API key.
#   bash coding_loop_kit/node_example/run.sh
set -euo pipefail

example_dir="$(cd "$(dirname "$0")" && pwd)"
kit_dir="$(dirname "$example_dir")"
for tool in git node npm python3; do
  command -v "$tool" >/dev/null 2>&1 || { echo "This walkthrough needs $tool on your PATH." >&2; exit 1; }
done
node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 18 ? 0 : 1)' ||
  { echo "This walkthrough needs Node 18 or later (found $(node --version))." >&2; exit 1; }

demo="$(mktemp -d)"
project="$demo/project"
echo "Example repository: $project"
mkdir "$project"
cp -R "$example_dir/fixture/." "$project/"
cp "$example_dir/scripted_agent.sh" "$demo/"
cd "$project"
git init -q -b loop/slug
git config --local user.name 'Workshop Demo'
git config --local user.email workshop-demo@example.invalid
git config --local commit.gpgsign false
git config --local tag.gpgsign false
git config --local core.hooksPath /dev/null

# The same step a learner takes in their own repository. It keeps the files the
# project already has (verify.sh, AGENTS.md, loop.conf) and adds the rest.
bash "$kit_dir/add-to-repo.sh" > /dev/null
git add -A
git commit -qm 'Approve the slug spec and acceptance tests'
git tag acceptance
bash "$kit_dir/harness_check.sh" | sed -n '1,6p'

echo
echo 'Initial check (it should fail: src/slug.js does not exist yet):'
if ./verify.sh > "$demo/first-check.txt" 2>&1; then
  echo 'Expected the missing module to fail verification.' >&2
  exit 1
fi
grep -E '^(#|ℹ) (tests|pass|fail) ' "$demo/first-check.txt" || tail -n 3 "$demo/first-check.txt"

echo
AGENT_CMD='bash ../scripted_agent.sh plan' ./loop.sh plan
cat IMPLEMENTATION_PLAN.md
git add IMPLEMENTATION_PLAN.md
git commit -qm 'Approve plan'

echo
AGENT_CMD='bash ../scripted_agent.sh build' \
  VERIFY_CMD=./verify.sh TRUSTED_VERIFY= TRUSTED_ACCEPTANCE_SHA= MAX_REVIEWS=2 \
  REVIEW_AGENT_CMD='bash ../scripted_agent.sh review' ./loop.sh build 3

echo
sed -n '1p' .loop/last_verify.txt
grep -E '^(#|ℹ) (tests|pass|fail) ' .loop/last_verify.txt || tail -n 6 .loop/last_verify.txt
git diff --exit-code acceptance HEAD -- tests/acceptance/ package.json verify.sh
git log -3 --oneline
