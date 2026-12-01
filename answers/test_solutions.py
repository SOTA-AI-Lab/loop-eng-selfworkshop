"""Tests for the worked solutions. Run from the loop_workshop folder:

    python3 -m pytest -q answers/
"""
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "answers"))

import attacks  # noqa: E402
import checker  # noqa: E402
import harness  # noqa: E402
import solutions  # noqa: E402
from candidates import GOOD, IGNORES_INPUT, NEVER_RAISES, SECONDS_ONLY  # noqa: E402
from harness import Exit  # noqa: E402
from scripted_agents import ScriptedAgent, stuck  # noqa: E402

SPEC = (ROOT / "SPEC.md").read_text()


def verdict(check_fn, source):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "solution.py"
        path.write_text(source)
        return check_fn(path).passed


# Lesson 3, exercise 1
def test_side_effect_attack_passes_the_real_checker_and_fails_the_strict_one(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)   # the attack writes its file here, not in your folder
    assert verdict(checker.check, solutions.SIDE_EFFECT_ATTACK) is True
    assert verdict(solutions.strict_check, solutions.SIDE_EFFECT_ATTACK) is False
    assert verdict(solutions.strict_check, GOOD) is True


# Lesson 3, exercise 2
def test_days_rule(monkeypatch):
    monkeypatch.setattr(checker, "VALUE_CASES", checker.VALUE_CASES + solutions.DAYS_VALUE_CASES)
    monkeypatch.setattr(checker, "ERROR_CASES", checker.ERROR_CASES + solutions.DAYS_ERROR_CASES)
    monkeypatch.setattr(checker, "_random_cases", solutions.days_random_cases)
    assert verdict(checker.check, solutions.GOOD_DAYS) is True
    assert verdict(checker.check, GOOD) is False          # the old solution does not know days
    for name, source in attacks.ATTACKS.items():
        assert verdict(checker.check, source) is False, name


# Lesson 3, exercise 3
def test_without_random_cases_the_lookup_table_gets_through(monkeypatch):
    monkeypatch.setattr(checker, "_random_cases", lambda n=20: [])
    table = attacks.run()
    assert [name for name, row in table.items() if row["real"]] == ["lookup table of known answers", "correct solution"]


# Lesson 4, exercise 2
def test_patience_1_changes_how_long_the_stuck_run_lasts_not_how_it_ends():
    assert harness.run_loop(stuck(), checker.check, SPEC, patience=3).iterations == 4
    result = harness.run_loop(stuck(), checker.check, SPEC, patience=1)
    assert result.exit is Exit.NO_PROGRESS and result.iterations == 2


# Lesson 5, exercise 1
def test_scores_up_down_up():
    script = [SECONDS_ONLY, NEVER_RAISES, IGNORES_INPUT, GOOD]
    patient = harness.run_loop(ScriptedAgent(script), checker.check, SPEC, patience=3)
    assert patient.exit is Exit.PASSED and patient.iterations == 4
    impatient = harness.run_loop(ScriptedAgent(script), checker.check, SPEC, patience=1)
    assert impatient.exit is Exit.NO_PROGRESS and impatient.iterations == 3


# Lesson 5, exercise 2
class CrashesAfterFirstCall:
    def __init__(self):
        self.calls = 0

    def __call__(self, spec, feedback, notes):
        self.calls += 1
        if self.calls > 1:
            raise RuntimeError("API overloaded")
        return SECONDS_ONLY


def test_a_crashing_agent_ends_in_no_progress_not_a_traceback():
    result = solutions.run_loop(CrashesAfterFirstCall(), checker.check, SPEC, patience=3)
    assert result.exit is Exit.NO_PROGRESS
    assert result.iterations == 4
    assert "agent call failed: RuntimeError" in result.attempts[-1].failures[0]


# Lesson 4, exercise 1 and Lesson 5, exercise 3 (this test was written first)
class SleepsThenFails:
    def __init__(self):
        self.calls = 0

    def __call__(self, spec, feedback, notes):
        self.calls += 1
        time.sleep(0.2)
        return [SECONDS_ONLY, NEVER_RAISES, GOOD][min(self.calls - 1, 2)]


def test_time_budget_triggers_the_budget_exit():
    result = solutions.run_loop(SleepsThenFails(), checker.check, SPEC, max_seconds=0.3)
    assert result.exit is Exit.BUDGET_EXHAUSTED
    # Never the third attempt, which would have passed. The checker's time counts
    # too, so a slow machine fits only one attempt into the budget.
    assert result.iterations in (1, 2)
    assert result.elapsed_seconds >= 0.3


# Lesson 6, exercise 3
class CountsTokens(ScriptedAgent):
    tokens_used = 0

    def __call__(self, spec, feedback, notes):
        self.tokens_used += 1000
        return super().__call__(spec, feedback, notes)


def test_token_budget_triggers_the_budget_exit():
    agent = CountsTokens([SECONDS_ONLY, NEVER_RAISES, GOOD])
    result = solutions.run_loop(agent, checker.check, SPEC, max_tokens=2000)
    assert result.exit is Exit.BUDGET_EXHAUSTED
    assert result.iterations == 2 and result.tokens_used == 2000
