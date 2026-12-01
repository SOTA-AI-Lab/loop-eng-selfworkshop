#!/usr/bin/env bash
# add-to-repo.sh: copy the loop files into a repository, for any assistant.
# It never overwrites a file and never commits.
#   cd your-repository && bash /path/to/coding_loop_kit/add-to-repo.sh
# The loop-setup skill does the same and also fills in your commands. Use this
# script when your tool has no skills, or when you want to do that step yourself.
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
TPL="$KIT/skills/loop-setup/templates"
TARGET="${1:-.}"
cd "$TARGET"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "add-to-repo: $(pwd) is not a git repository" >&2; exit 1; }
# The loop files belong at the root of the repository, wherever this was called from.
cd "$(git rev-parse --show-toplevel)"

added=""; kept=""
put() {  # source, destination
  if [ -e "$2" ]; then kept="$kept $2"; else mkdir -p "$(dirname "$2")"; cp "$1" "$2"; added="$added $2"; fi
}
for f in loop.sh verify.sh loop.conf PROMPT_plan.md PROMPT_build.md PROMPT_review.md IMPLEMENTATION_PLAN.md AGENTS.md; do
  put "$TPL/$f" "$f"
done
put "$TPL/spec-template.md" specs/_template.md
# Claude Code: a CLAUDE.md that imports AGENTS.md, so all three assistants read one file.
put "$TPL/CLAUDE.md" CLAUDE.md
mkdir -p tests/acceptance
[ -n "$(ls -A tests/acceptance)" ] || : > tests/acceptance/.gitkeep
chmod +x loop.sh verify.sh
if ! git check-ignore -q .loop 2>/dev/null; then echo ".loop/" >> .gitignore; added="$added .gitignore(.loop/)"; fi

echo "Added: ${added:- nothing}"
echo "Kept:  ${kept:- nothing} (already there, not overwritten)"
cat <<'NEXT'

Next steps
1. Fill in the two files that depend on your project. Do it by hand, or paste
   this to any coding assistant:

     Fill in verify.sh and AGENTS.md with this project's real install, test,
     lint and typecheck commands. Run each command once to confirm it works.
     Replace the "not configured" line in verify.sh. Keep AGENTS.md under 40
     lines. Do not commit.

2. Review the new files and commit them yourself.
NEXT
echo "3. See where you stand:  bash $KIT/harness_check.sh"
