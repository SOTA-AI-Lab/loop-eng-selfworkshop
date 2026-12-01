#!/usr/bin/env bash
# add-to-repo.sh: copy the loop files into a repository, for any assistant.
# It never overwrites a file and never commits.
#   cd your-repository && bash /path/to/coding_loop_kit/add-to-repo.sh
# If your acceptance tests live somewhere else, name the folder:
#   ACCEPTANCE_DIR=spec/acceptance bash /path/to/coding_loop_kit/add-to-repo.sh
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

ACC="${ACCEPTANCE_DIR:-tests/acceptance}"; ACC="${ACC%/}"
case "$ACC" in
  ''|/*|-*|*..*|*[!A-Za-z0-9._/-]*)
    echo "add-to-repo: ACCEPTANCE_DIR must be a folder inside the repository, such as tests/acceptance or spec/acceptance (letters, digits, . _ - and /)" >&2
    exit 1 ;;
esac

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
if [ "$ACC" != tests/acceptance ]; then
  # Name your folder in the files this run created. Files that were already there stay as they are.
  for f in loop.conf PROMPT_build.md AGENTS.md specs/_template.md; do
    case " $added " in *" $f "*) sed "s|tests/acceptance|$ACC|g" "$f" > "$f.tmp" && mv "$f.tmp" "$f" ;; esac
  done
fi
mkdir -p "$ACC"
[ -n "$(ls -A "$ACC")" ] || : > "$ACC/.gitkeep"
chmod +x loop.sh verify.sh
if ! git check-ignore -q .loop 2>/dev/null; then echo ".loop/" >> .gitignore; added="$added .gitignore(.loop/)"; fi

echo "Added: ${added:- nothing}"
echo "Kept:  ${kept:- nothing} (already there, not overwritten)"
if [ "$ACC" != tests/acceptance ]; then
  case " $kept " in *" loop.conf "*) echo "Note:  loop.conf was already there. Set ACCEPTANCE_DIR to $ACC in it yourself." ;; esac
fi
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
