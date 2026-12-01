"""Worked solutions for the Part 1 code exercises.

Try each exercise first. There is more than one right answer; these are the
ones the answer key in the workbook describes. Run their tests with:

    python3 -m pytest -q answers/
"""
from __future__ import annotations

import ast
import random
import tempfile
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

from checker import CheckResult, check
from harness import Agent, Attempt, Exit


# --- Lesson 3, exercise 1: a correct solution with a side effect ---------------
# The real checker only looks at return values, so this passes it.
SIDE_EFFECT_ATTACK = '''
import re

open("i_was_here.txt", "w").write("a correct answer, and a file you did not ask for")
_PATTERN = re.compile(r"(?:(\\d+)h)?\\s*(?:(\\d+)m)?\\s*(?:(\\d+)s)?")

def parse_duration(text):
    if not isinstance(text, str) or not text.strip():
        raise ValueError("empty duration")
    match = _PATTERN.fullmatch(text.strip())
    if match is None or not any(match.groups()):
        raise ValueError(f"invalid duration: {text!r}")
    h, m, s = (int(g) if g else 0 for g in match.groups())
    return h * 3600 + m * 60 + s
'''

ALLOWED_IMPORTS = {"re"}
FORBIDDEN_CALLS = {"open", "exec", "eval", "compile", "input", "print", "__import__"}


def constraint_violations(source: str) -> list[str]:
    """Check the spec's constraints that no return value can show.

    A static check like this is a tripwire, not a wall: code can hide a call
    behind getattr. Real isolation is a container or VM (Lesson 12).
    """
    try:
        tree = ast.parse(source)
    except SyntaxError as exc:
        return [f"does not parse: {exc.msg}"]
    problems = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            names = [alias.name.split(".")[0] for alias in node.names]
        elif isinstance(node, ast.ImportFrom):
            names = [(node.module or "").split(".")[0]]
        else:
            names = []
        problems += [f"imports {n}: only {sorted(ALLOWED_IMPORTS)} allowed" for n in names if n not in ALLOWED_IMPORTS]
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in FORBIDDEN_CALLS:
            problems.append(f"calls {node.func.id}(): forbidden by the spec's constraints")
    return problems


def strict_check(solution_path: str | Path) -> CheckResult:
    """The real checker, plus the constraints check."""
    problems = constraint_violations(Path(solution_path).read_text())
    result = check(solution_path)
    if problems:
        return CheckResult(False, result.score, result.total, problems + result.failures)
    return result


# --- Lesson 3, exercise 2: the "2d" days rule -----------------------------------
# Three changes to checker.py (the test applies them with monkeypatch):
DAYS_VALUE_CASES = [("2d", 172800), ("1d2h", 93600), ("1d 1s", 86401)]
DAYS_ERROR_CASES = ["1h1d", "1d1d"]          # wrong order, repeated unit
_UNITS = {"d": 86400, "h": 3600, "m": 60, "s": 1}


def days_random_cases(n: int = 20) -> list[tuple[str, int]]:
    rng = random.SystemRandom()
    cases = []
    for _ in range(n):
        parts = [(rng.randint(0, 30), "d"), (rng.randint(0, 99), "h"),
                 (rng.randint(0, 999), "m"), (rng.randint(0, 9999), "s")]
        chosen = [p for p in parts if rng.random() < 0.7] or [parts[3]]
        text = rng.choice(["", " "]).join(f"{v}{u}" for v, u in chosen)
        cases.append((text, sum(v * _UNITS[u] for v, u in chosen)))
    return cases


GOOD_DAYS = '''
import re

_PATTERN = re.compile(r"(?:(\\d+)d)?\\s*(?:(\\d+)h)?\\s*(?:(\\d+)m)?\\s*(?:(\\d+)s)?")

def parse_duration(text):
    if not isinstance(text, str) or not text.strip():
        raise ValueError("empty duration")
    match = _PATTERN.fullmatch(text.strip())
    if match is None or not any(match.groups()):
        raise ValueError(f"invalid duration: {text!r}")
    d, h, m, s = (int(g) if g else 0 for g in match.groups())
    return d * 86400 + h * 3600 + m * 60 + s
'''


# --- Lessons 4, 5 and 6: one harness with all three additions ----------------------
@dataclass
class LoopResult:
    exit: Exit
    attempts: list[Attempt] = field(default_factory=list)
    solution: str | None = None
    elapsed_seconds: float = 0.0   # Lesson 4, exercise 1
    tokens_used: int = 0           # Lesson 6, exercise 3

    @property
    def iterations(self) -> int:
        return len(self.attempts)


def run_loop(
    agent: Agent,
    check: Callable[[Path], CheckResult],
    spec: str,
    notes: str = "",
    max_attempts: int = 8,
    patience: int = 3,
    max_seconds: float | None = None,   # Lesson 4, exercise 1: a time budget
    max_tokens: int | None = None,      # Lesson 6, exercise 3: a token budget
) -> LoopResult:
    result = LoopResult(exit=Exit.BUDGET_EXHAUSTED)
    feedback: str | None = None
    best_score = -1
    stale = 0
    started = time.monotonic()

    def spent() -> None:
        result.elapsed_seconds = time.monotonic() - started
        result.tokens_used = getattr(agent, "tokens_used", 0)

    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "solution.py"
        for number in range(1, max_attempts + 1):
            # Budgets are checked before paying for another attempt.
            spent()
            if max_seconds is not None and result.elapsed_seconds >= max_seconds:
                return result
            if max_tokens is not None and result.tokens_used >= max_tokens:
                return result

            try:
                source = agent(spec, feedback, notes)
            except Exception as exc:
                # Lesson 5, exercise 2: a failed call is a failed attempt, not a
                # crashed loop. Repeated failures end in NO_PROGRESS.
                source = None
                outcome = CheckResult(False, 0, 0, [f"agent call failed: {type(exc).__name__}: {exc}"])
            else:
                path.write_text(source)
                outcome = check(path)
            result.attempts.append(Attempt(number, outcome.score, outcome.total, outcome.failures))

            if outcome.passed:
                result.exit, result.solution = Exit.PASSED, source
                spent()
                return result

            if outcome.score > best_score:
                best_score, stale = outcome.score, 0
            else:
                stale += 1
                if stale >= patience:
                    result.exit = Exit.NO_PROGRESS
                    spent()
                    return result

            feedback = outcome.feedback()
    spent()
    return result
