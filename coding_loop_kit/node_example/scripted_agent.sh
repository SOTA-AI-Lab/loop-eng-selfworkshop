#!/usr/bin/env bash
# A scripted stand-in for a coding assistant, for the Node walkthrough.
# It reads the prompt on stdin and ignores it, then plays one phase: plan, build or review.
set -euo pipefail
cat > /dev/null

case "$1" in
  plan)
    cat > IMPLEMENTATION_PLAN.md <<'PLAN'
# Slug plan

- [ ] Turn a title into lowercase words joined by hyphens
- [ ] Handle every separator and reject input that has no slug
PLAN
    ;;
  build)
    mkdir -p src
    if [ ! -f src/slug.js ]; then
      cat > src/slug.js <<'JS'
'use strict';

function slugify(title) {
  return title.toLowerCase().split(' ').join('-');
}

module.exports = { slugify };
JS
      summary='Join lowercase words with hyphens'
    else
      cat > src/slug.js <<'JS'
'use strict';

function slugify(title) {
  if (typeof title !== 'string') throw new TypeError('title must be a string');
  const slug = title
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  if (slug === '') throw new RangeError('title has no letter or digit');
  return slug;
}

module.exports = { slugify };
JS
      summary='Handle every separator and reject input that has no slug'
    fi
    node -e '
const fs = require("node:fs");
const plan = fs.readFileSync("IMPLEMENTATION_PLAN.md", "utf8");
fs.writeFileSync("IMPLEMENTATION_PLAN.md", plan.replace("- [ ]", "- [x]"));
'
    printf '%s\n' "$summary" > .loop/commit_msg.txt
    ;;
  review)
    read -r candidate < .loop/review-candidate
    # A scripted reviewer can only check scope: the change stays in the source file and the plan.
    git diff --exit-code acceptance "$candidate" -- . ':(exclude)IMPLEMENTATION_PLAN.md' ':(exclude)src/slug.js' >&2
    printf 'clean %s\n' "$candidate" > .loop/review-result
    ;;
  *) echo "Unknown scripted phase: $1" >&2; exit 1 ;;
esac

printf '{"total_cost_usd":0}\n'
