"""Scripted agents: stand-ins for a model. They cost nothing and behave the
same way every time, so you can test the harness itself."""
from __future__ import annotations

from candidates import GOOD, IGNORES_INPUT, NEVER_RAISES, SECONDS_ONLY


class ScriptedAgent:
    """Plays a fixed list of attempts in order, then repeats the last one."""

    def __init__(self, script: list[str]):
        self.script = script
        self.calls = 0
        self.seen_feedback: list[str | None] = []

    def __call__(self, spec: str, feedback: str | None, notes: str) -> str:
        self.seen_feedback.append(feedback)
        source = self.script[min(self.calls, len(self.script) - 1)]
        self.calls += 1
        return source


def converging() -> ScriptedAgent:
    """Gets a bit better each time and succeeds on attempt 3."""
    return ScriptedAgent([SECONDS_ONLY, NEVER_RAISES, GOOD])


def stuck() -> ScriptedAgent:
    """Submits the same wrong answer forever."""
    return ScriptedAgent([IGNORES_INPUT])


class NoteReadingAgent:
    """Simulates an agent that uses notes: each lesson in the notes lets it
    skip one mistake it would otherwise make."""

    def __init__(self):
        self.calls = 0

    def __call__(self, spec: str, feedback: str | None, notes: str) -> str:
        script = []
        if "must not raise" not in notes:
            script.append(SECONDS_ONLY)
        if "must raise ValueError" not in notes:
            script.append(NEVER_RAISES)
        script.append(GOOD)
        source = script[min(self.calls, len(script) - 1)]
        self.calls += 1
        return source
