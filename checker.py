"""Checker: decides whether a candidate solution.py meets SPEC.md.

The candidate runs in a separate process with a timeout, so a crash or an
infinite loop in the candidate cannot take the harness down with it.
"""
from __future__ import annotations

import json
import random
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

TIMEOUT_SECONDS = 2

# Fixed cases: specific inputs with specific expected values.
VALUE_CASES = [
    ("45s", 45), ("2m", 120), ("1h", 3600),
    ("1h30m", 5400), ("1h5m10s", 3910), ("1h 30m", 5400),
]
ERROR_CASES = ["", "abc", "5x", "-1h", "30m1h", "1h1h", "90"]

# Runs inside the child process. Prints one JSON object per case.
_RUNNER = r"""
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("solution", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
for text in json.loads(sys.argv[2]):
    try:
        out = mod.parse_duration(text)
        print(json.dumps({"ok": True, "type": type(out).__name__, "value": repr(out)}))
    except ValueError:
        print(json.dumps({"ok": False, "error": "ValueError"}))
    except Exception as exc:
        print(json.dumps({"ok": False, "error": type(exc).__name__}))
"""


@dataclass
class CheckResult:
    passed: bool
    score: int
    total: int
    failures: list[str] = field(default_factory=list)

    def feedback(self) -> str:
        if self.passed:
            return "All checks passed."
        lines = [f"{self.score}/{self.total} checks passed. Failures:"]
        return "\n".join(lines + [f"- {f}" for f in self.failures])


def _random_cases(n: int = 20) -> list[tuple[str, int]]:
    """Fresh cases on every run, so a lookup table of known answers fails.

    A random case never has the same answer as a fixed example. Otherwise a
    solution that always returns 3600 would now and then score an extra point
    by luck, and the loop would count that luck as progress.
    """
    rng = random.SystemRandom()
    fixed_answers = {expected for _, expected in VALUE_CASES}
    cases = []
    while len(cases) < n:
        h, m, s = rng.randint(0, 99), rng.randint(0, 999), rng.randint(0, 9999)
        parts = [(h, "h"), (m, "m"), (s, "s")]
        chosen = [p for p in parts if rng.random() < 0.7] or [parts[2]]
        text = rng.choice(["", " "]).join(f"{v}{u}" for v, u in chosen)
        expected = sum(v * {"h": 3600, "m": 60, "s": 1}[u] for v, u in chosen)
        if expected in fixed_answers:
            continue
        cases.append((text, expected))
    return cases


def check(solution_path: str | Path) -> CheckResult:
    value_cases = VALUE_CASES + _random_cases()
    inputs = [t for t, _ in value_cases] + ERROR_CASES
    total = len(inputs)
    try:
        proc = subprocess.run(
            [sys.executable, "-I", "-c", _RUNNER, str(solution_path), json.dumps(inputs)],
            capture_output=True, text=True, timeout=TIMEOUT_SECONDS,
        )
    except subprocess.TimeoutExpired:
        return CheckResult(False, 0, total, [f"timed out after {TIMEOUT_SECONDS}s"])

    rows = []
    for line in proc.stdout.splitlines():
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            return CheckResult(False, 0, total, ["solution printed to stdout; it must not print"])
    if len(rows) != total:
        err = (proc.stderr.strip().splitlines() or ["no output"])[-1]
        return CheckResult(False, 0, total, [f"solution did not run: {err}"])

    failures = []
    for (text, expected), row in zip(value_cases, rows):
        if not row["ok"]:
            failures.append(f"parse_duration({text!r}) raised {row['error']}, expected {expected}")
        elif row["type"] != "int":
            failures.append(f"parse_duration({text!r}) returned {row['type']}, expected int")
        elif row["value"] != repr(expected):
            failures.append(f"parse_duration({text!r}) returned {row['value']}, expected {expected}")
    for text, row in zip(ERROR_CASES, rows[len(value_cases):]):
        if row["ok"]:
            failures.append(f"parse_duration({text!r}) returned {row['value']}, expected ValueError")
        elif row["error"] != "ValueError":
            failures.append(f"parse_duration({text!r}) raised {row['error']}, expected ValueError")

    score = total - len(failures)
    return CheckResult(not failures, score, total, failures[:8])


def weak_check(solution_path: str | Path) -> CheckResult:
    """A deliberately bad checker, kept for Lesson 3. Do not use it in a loop.

    It only asks: does the function exist and return an int for one input?
    """
    try:
        proc = subprocess.run(
            [sys.executable, "-I", "-c", _RUNNER, str(solution_path), json.dumps(["1h"])],
            capture_output=True, text=True, timeout=TIMEOUT_SECONDS,
        )
        row = json.loads(proc.stdout.splitlines()[0])
        ok = row["ok"] and row["type"] == "int"
    except Exception:
        ok = False
    return CheckResult(ok, int(ok), 1, [] if ok else ["did not return an int for '1h'"])


if __name__ == "__main__":
    print(check(sys.argv[1]).feedback())
