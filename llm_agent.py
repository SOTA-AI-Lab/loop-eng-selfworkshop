"""Lesson 6: a real model in the same harness, in plain Python.

    pip install anthropic
    export ANTHROPIC_API_KEY=...
    python llm_agent.py

The script's own API call has not been run by this project. Its prompts were
run once through a relay: see the answer key. The harness, checker and
memory it plugs into are tested in test_loop.py.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

if sys.version_info < (3, 10):
    raise SystemExit(
        f"This workshop needs Python 3.10 or later, and this is Python {sys.version_info[0]}.{sys.version_info[1]}.\n"
        "Activate the workshop's virtual environment first: see Setup in docs/workbook.md."
    )

from checker import check
from harness import run_loop
from memory import load_notes, save_notes

MODEL = "claude-sonnet-5-5"  # change to any model you have access to
NOTES_FILE = Path(__file__).with_name("notes.md")
SPEC = Path(__file__).with_name("SPEC.md").read_text()

SYSTEM = (
    "You write one Python file that satisfies a spec. "
    "Reply with the complete file in a single ```python block and nothing else."
)


def extract_code(reply: str) -> str:
    match = re.search(r"```(?:python)?\n(.*?)```", reply, re.DOTALL)
    return match.group(1) if match else reply


class ModelAgent:
    def __init__(self, model: str = MODEL):
        import anthropic  # imported here so the rest of the workshop runs without it
        self.client = anthropic.Anthropic()
        self.model = model
        self.tokens_used = 0

    def __call__(self, spec: str, feedback: str | None, notes: str) -> str:
        prompt = f"<spec>\n{spec}\n</spec>\n"
        if notes:
            prompt += f"\n<notes_from_earlier_runs>\n{notes}</notes_from_earlier_runs>\n"
        if feedback:
            prompt += f"\n<checker_feedback_on_your_last_attempt>\n{feedback}\n</checker_feedback_on_your_last_attempt>\n"
        reply = self.client.messages.create(
            model=self.model, max_tokens=2000, system=SYSTEM,
            messages=[{"role": "user", "content": prompt}],
        )
        self.tokens_used += reply.usage.input_tokens + reply.usage.output_tokens
        return extract_code(reply.content[0].text)


if __name__ == "__main__":
    agent = ModelAgent()
    result = run_loop(agent, check, SPEC, notes=load_notes(NOTES_FILE), max_attempts=6)
    save_notes(NOTES_FILE, result)
    print(f"exit={result.exit.value} attempts={result.iterations} tokens={agent.tokens_used}")
    for a in result.attempts:
        print(f"  attempt {a.number}: {a.score}/{a.total}")
