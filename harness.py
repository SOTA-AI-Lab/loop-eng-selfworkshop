"""The harness: the code around the agent.

It decides what the agent sees (spec, feedback, notes), checks the work,
and stops the loop. There are exactly three ways out.
"""
from __future__ import annotations

import tempfile
from dataclasses import dataclass, field
from enum import Enum
from pathlib import Path
from typing import Callable, Protocol

from checker import CheckResult


class Exit(Enum):
    PASSED = "passed"                      # the checker accepted an attempt
    BUDGET_EXHAUSTED = "budget_exhausted"  # ran out of allowed attempts
    NO_PROGRESS = "no_progress"            # score stopped improving


class Agent(Protocol):
    def __call__(self, spec: str, feedback: str | None, notes: str) -> str:
        """Return the full source of solution.py."""


@dataclass
class Attempt:
    number: int
    score: int
    total: int
    failures: list[str]


@dataclass
class LoopResult:
    exit: Exit
    attempts: list[Attempt] = field(default_factory=list)
    solution: str | None = None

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
) -> LoopResult:
    """Ask, check, feed back, repeat.

    max_attempts: the budget. Swap in tokens or dollars for a real model.
    patience: attempts allowed without beating the best score so far.
    notes: text from earlier runs. The agent can read it and cannot change it.
    """
    result = LoopResult(exit=Exit.BUDGET_EXHAUSTED)
    feedback: str | None = None
    best_score = -1
    stale = 0

    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "solution.py"
        for number in range(1, max_attempts + 1):
            source = agent(spec, feedback, notes)
            path.write_text(source)
            outcome = check(path)
            result.attempts.append(Attempt(number, outcome.score, outcome.total, outcome.failures))

            if outcome.passed:
                result.exit, result.solution = Exit.PASSED, source
                return result

            if outcome.score > best_score:
                best_score, stale = outcome.score, 0
            else:
                stale += 1
                if stale >= patience:
                    result.exit = Exit.NO_PROGRESS
                    return result

            feedback = outcome.feedback()
    return result
