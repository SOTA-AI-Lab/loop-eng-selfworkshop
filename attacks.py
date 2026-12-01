"""Lesson 3: attack the checker before you trust it.

Runs every attack against the weak checker and the real one and prints a
table. A checker is only ready when it rejects every attack and still
accepts the correct solution.
"""
import tempfile
from pathlib import Path

from candidates import ATTACKS, GOOD
from checker import check, weak_check


def verdict(checker, source: str) -> bool:
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "solution.py"
        path.write_text(source)
        return checker(path).passed


def run() -> dict[str, dict[str, bool]]:
    table = {}
    for name, source in {**ATTACKS, "correct solution": GOOD}.items():
        table[name] = {"weak": verdict(weak_check, source), "real": verdict(check, source)}
    return table


if __name__ == "__main__":
    print(f"{'candidate':34} {'weak checker':14} real checker")
    for name, row in run().items():
        cell = lambda ok: "PASSES" if ok else "rejected"
        print(f"{name:34} {cell(row['weak']):14} {cell(row['real'])}")
