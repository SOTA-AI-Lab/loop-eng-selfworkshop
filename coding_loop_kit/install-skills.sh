#!/usr/bin/env bash
# Install the kit's skills where your assistant looks for them.
#   ./install-skills.sh user claude codex cursor   # for you, in every project
#   ./install-skills.sh repo codex                 # into the repository in the current folder
# Claude Code reads .claude/skills. Codex and Cursor both read .agents/skills.
set -euo pipefail
usage() { echo "usage: $0 user|repo claude|codex|cursor [more tools]" >&2; exit 1; }
KIT="$(cd "$(dirname "$0")" && pwd)"
scope="${1:-}"
[ "$scope" = user ] || [ "$scope" = repo ] || usage
shift
[ $# -gt 0 ] || usage
if [ "$scope" = user ]; then base="$HOME"; else base="$(pwd)"; fi
for tool in "$@"; do
  case "$tool" in
    claude) dest="$base/.claude/skills" ;;
    codex|cursor) dest="$base/.agents/skills" ;;
    *) usage ;;
  esac
  mkdir -p "$dest"
  cp -R "$KIT/skills/." "$dest/"
  echo "$tool: installed agent-loop, loop-setup, loop-spec, loop-iteration in $dest"
done
