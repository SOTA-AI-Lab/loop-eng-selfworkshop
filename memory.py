"""Memory between runs: notes about what failed last time.

The harness owns the notes file. The agent only ever receives the text,
so it can learn from the notes and cannot rewrite them to suit itself.
"""
from __future__ import annotations

import re
from pathlib import Path

from harness import LoopResult


def load_notes(path: str | Path) -> str:
    path = Path(path)
    return path.read_text() if path.exists() else ""


def _generalise(failure: str) -> str:
    """Turn one failing case into a reusable lesson (drop the specific input)."""
    if "expected ValueError" in failure:
        return "Invalid input must raise ValueError; do not return a value for it."
    if "raised" in failure and "expected" in failure:
        return "Valid combined durations (hours, minutes, seconds, optional spaces) must not raise."
    if "expected int" in failure:
        return "Return an int, not another type."
    if "timed out" in failure:
        return "The function must return quickly."
    return re.sub(r"\(.*?\)", "(...)", failure, count=1)


def save_notes(path: str | Path, result: LoopResult) -> str:
    """Append lessons from this run. Returns the full notes text."""
    lessons: list[str] = []
    for attempt in result.attempts:
        for failure in attempt.failures:
            lesson = _generalise(failure)
            if lesson not in lessons:
                lessons.append(lesson)
    existing = load_notes(path)
    new = [l for l in lessons if l not in existing]
    if new:
        text = existing + "".join(f"- {l}\n" for l in new)
        Path(path).write_text(text)
        return text
    return existing
