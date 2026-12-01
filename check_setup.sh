#!/usr/bin/env bash
# check_setup.sh: is this machine ready for the workshop? It only looks; it changes nothing.
#   bash check_setup.sh [--scripted]
# Works on macOS and Linux (including WSL). Exit code 0 means ready.
set -u
passed=0; missing=0

ok()   { printf '  ok       %s\n' "$1"; passed=$((passed + 1)); }
note() { printf '  note     %s\n' "$1"; }
miss() { printf '  MISSING  %s\n           fix: %s\n' "$1" "$2"; missing=$((missing + 1)); }
have() { command -v "$1" >/dev/null 2>&1; }
usage() {
  echo "Usage: bash check_setup.sh [--scripted]"
  echo "  --scripted  Check prerequisites for the no-account walkthrough."
}

if [ "$#" -gt 1 ]; then usage >&2; exit 2; fi
case "${1:-}" in
  "") mode=live ;;
  --scripted) mode=scripted ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

case "$(uname -s)" in
  Darwin) platform=macOS ;;
  Linux)  platform=Linux ;;
  *)      platform="$(uname -s)" ;;
esac
# How to install a package on this machine, for the "fix" hints.
if [ "$platform" = macOS ]; then
  install="brew install"; pyvenv_pkg="python"; profile="~/.zshrc"
elif have apt-get; then
  install="sudo apt install -y"; pyvenv_pkg="python3 python3-venv python3-pip"; profile="~/.bashrc"
elif have dnf; then
  install="sudo dnf install -y"; pyvenv_pkg="python3 python3-pip"; profile="~/.bashrc"
else
  install="install with your package manager:"; pyvenv_pkg="python3"; profile="~/.bashrc"
fi
wsl=""
if [ "$platform" = Linux ] && grep -qi microsoft /proc/version 2>/dev/null; then wsl=", inside WSL"; fi
echo "Platform: $platform ($(uname -m)$wsl), bash ${BASH_VERSION:-unknown}"

echo
echo "Required"
if have git; then
  ok "git: $(git --version | head -n 1)"
  if [ "$mode" = scripted ]; then
    note "the walkthrough sets a Git identity in its disposable repository"
  elif [ -n "$(git config user.email 2>/dev/null)" ] && [ -n "$(git config user.name 2>/dev/null)" ]; then
    ok "git identity: configured for this directory"
  else
    identity_scope=--local
    if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" != true ]; then identity_scope=--global; fi
    miss "git identity (the loop makes commits)" "git config $identity_scope user.name \"Your Name\" && git config $identity_scope user.email you@example.com"
  fi
else
  if [ "$platform" = macOS ]; then miss "git" "xcode-select --install"; else miss "git" "$install git"; fi
fi

if have python3; then
  pyver="$(python3 -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])' 2>/dev/null || echo unknown)"
  if python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
    ok "python3: $pyver"
  else
    miss "python3 3.10 or later (found $pyver)" "$install $pyvenv_pkg"
  fi
  if python3 -c 'import pytest' 2>/dev/null; then
    ok "pytest: $(python3 -c 'import pytest; print(pytest.__version__)')"
  else
    miss "pytest for this python3" "python3 -m venv ~/.venvs/loop && source ~/.venvs/loop/bin/activate && python3 -m pip install pytest"
  fi
else
  miss "python3" "$install $pyvenv_pkg"
fi

if [ "$mode" = live ]; then
  echo
  echo "Assistants (you need at least one)"
  found=0
  for pair in "claude:Claude Code" "codex:Codex"; do
    cmd="${pair%%:*}"; name="${pair#*:}"
    if have "$cmd"; then
      ok "$name: $cmd is on your PATH"
      found=$((found + 1))
    elif [ -x "$HOME/.local/bin/$cmd" ]; then
      note "$name is installed in ~/.local/bin, which is not on your PATH. Add this line to $profile and open a new terminal:"
      note "    export PATH=\"\$HOME/.local/bin:\$PATH\""
    else
      note "$name: not installed"
    fi
  done
  # The Cursor CLI installs as cursor-agent and as agent. Another assistant also
  # installs a command called agent, so that name alone does not prove which tool it is.
  if have cursor-agent; then
    ok "Cursor CLI: cursor-agent is on your PATH"
    found=$((found + 1))
  elif have agent; then
    agent_version="$(agent --version 2>/dev/null < /dev/null)"
    agent_version="${agent_version%%$'\n'*}"
    case "$agent_version" in
      *[Gg]rok*)
        note "the agent command here is another tool ($agent_version), not the Cursor CLI."
        note "    The loop will not run it as Cursor. To use it, set AGENT_CMD yourself." ;;
      *)
        ok "Cursor CLI: agent is on your PATH"
        found=$((found + 1)) ;;
    esac
  elif [ -x "$HOME/.local/bin/cursor-agent" ] || [ -x "$HOME/.local/bin/agent" ]; then
    note "Cursor CLI is installed in ~/.local/bin, which is not on your PATH. Add this line to $profile and open a new terminal:"
    note "    export PATH=\"\$HOME/.local/bin:\$PATH\""
  else
    note "Cursor CLI: not installed"
  fi
  if [ "$found" -eq 0 ]; then
    miss "an assistant CLI" "install one: Claude Code, Codex or the Cursor CLI (commands are in the workbook's setup section)"
  else
    note "Sign-in is not checked here. The headless pass in Lesson 4 proves it."
  fi
fi

echo
echo "Recommended"
if have jq; then ok "jq"; else note "jq not found: fine, the loop reads costs with python3 instead"; fi
if [ -n "${VIRTUAL_ENV:-}" ]; then
  ok "Python virtual environment active: $VIRTUAL_ENV"
else
  note "no Python virtual environment is active. If pytest lives in one, run its activate line in every new terminal."
fi
if [ "$mode" = live ]; then
  if [ -f "$HOME/.claude/skills/agent-loop/SKILL.md" ] || [ -f "$HOME/.agents/skills/agent-loop/SKILL.md" ]; then
    ok "workshop skills installed"
  else
    note "workshop skills not installed yet: that is Lesson 0"
  fi
fi

echo
if [ "$missing" -eq 0 ]; then
  if [ "$mode" = scripted ]; then
    echo "Ready: $passed checks passed. Continue with the no-account walkthrough."
  else
    echo "Ready: $passed checks passed. From the workshop root, run: bash coding_loop_kit/tests/test_loop.sh"
  fi
  exit 0
fi
echo "Not ready: fix the $missing MISSING item(s) above, then run this again."
exit 1
