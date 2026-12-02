"""Lesson 7: the same task with LangChain Deep Agents.

    pip install deepagents        (the package needs Python 3.11 or later)
    export ANTHROPIC_API_KEY=...
    python deep_agents_loop.py

Run once against the real library on 2026-12-01: deepagents 0.7.44 on Python
3.12 passed in one submission. The token count this script prints was added
after that run and has only been tested with a stand-in for the package. It
uses only the API shown in the Deep Agents quickstart: create_deep_agent with
model, tools and system_prompt, then agent.invoke with a list of messages.
test_deep_agents.py covers the tools, the exits and those arguments with the
stand-in. Check the current docs if a call fails:
https://docs.langchain.com/oss/python/deepagents/quickstart

What changes compared with harness.py: the framework runs the inner loop.
The agent decides when to call the checker and when to try again. Your
harness shrinks to two tools and an outer budget, and the final verdict
still comes from your checker, never from the agent's own report.
"""
import sys
import tempfile
from pathlib import Path

try:
    from deepagents import create_deep_agent
except ImportError as error:
    if error.name != "deepagents":
        raise
    raise SystemExit(
        "deep_agents_loop.py needs the deepagents package, and that package needs Python 3.11 or later.\n"
        f"This is Python {sys.version_info[0]}.{sys.version_info[1]}. With Python 3.11 or later active, run:\n"
        "    python3 -m pip install deepagents"
    ) from error

from checker import check
from harness import Attempt, Exit, LoopResult
from memory import load_notes, save_notes

MODEL = "anthropic:claude-sonnet-5-5"  # provider:model string
MAX_SUBMISSIONS = 6
PATIENCE = 3
NOTES_FILE = Path(__file__).with_name("notes.md")
SPEC = Path(__file__).with_name("SPEC.md").read_text()

state = {"result": LoopResult(exit=Exit.BUDGET_EXHAUSTED), "best": -1, "stale": 0, "done": False}


def read_notes() -> str:
    """Read notes about what failed in earlier runs. Read-only."""
    return load_notes(NOTES_FILE) or "No notes yet."


def submit_solution(source: str) -> str:
    """Submit the complete source of solution.py. Returns the checker's verdict."""
    result = state["result"]
    if state["done"]:
        return "The loop has ended. Stop and report."
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "solution.py"
        path.write_text(source)
        outcome = check(path)
    result.attempts.append(Attempt(len(result.attempts) + 1, outcome.score, outcome.total, outcome.failures))

    if outcome.passed:
        result.exit, result.solution, state["done"] = Exit.PASSED, source, True
        return "PASSED. Stop now."
    if outcome.score > state["best"]:
        state["best"], state["stale"] = outcome.score, 0
    else:
        state["stale"] += 1
    if state["stale"] >= PATIENCE:
        result.exit, state["done"] = Exit.NO_PROGRESS, True
        return "No progress in the last attempts. Stop now."
    if len(result.attempts) >= MAX_SUBMISSIONS:
        state["done"] = True
        return "Budget exhausted. Stop now."
    return outcome.feedback()


SYSTEM_PROMPT = f"""You implement one Python file to satisfy a spec.

First call read_notes. Then write solution.py and call submit_solution with
the complete source. Read the verdict, fix the failures, and submit again.
Stop when a verdict tells you to stop. Only submit_solution decides whether
the work is done.

<spec>
{SPEC}
</spec>
"""

def tokens_used(final_state) -> str:
    """Tokens of the main agent's model calls, for the comparison in Lesson 7.

    LangChain puts a usage_metadata dict on each model message. If the
    library's result does not look like that, say so and never fail the run.
    """
    try:
        usages = [getattr(m, "usage_metadata", None) for m in final_state["messages"]]
        counts = [u["total_tokens"] for u in usages if u]
        return str(sum(counts)) if counts else "not reported"
    except Exception:
        return "not reported"


def main() -> LoopResult:
    agent = create_deep_agent(
        model=MODEL,
        tools=[read_notes, submit_solution],
        system_prompt=SYSTEM_PROMPT,
    )
    final_state = agent.invoke({"messages": [{"role": "user", "content": "Implement the spec."}]})
    result = state["result"]
    save_notes(NOTES_FILE, result)
    print(f"exit={result.exit.value} submissions={result.iterations} tokens={tokens_used(final_state)}")
    return result


if __name__ == "__main__":
    main()
