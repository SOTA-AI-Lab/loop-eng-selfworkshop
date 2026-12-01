"""Tests for the harness and checker. No model calls. Run: pytest -q"""
from pathlib import Path

import attacks
from checker import check
from harness import Exit, run_loop
from memory import load_notes, save_notes
from scripted_agents import NoteReadingAgent, ScriptedAgent, converging, stuck
from candidates import NEVER_RAISES, SECONDS_ONLY

SPEC = Path(__file__).with_name("SPEC.md").read_text()


def test_real_checker_rejects_every_attack_and_accepts_the_correct_solution():
    table = attacks.run()
    for name, row in table.items():
        assert row["real"] == (name == "correct solution"), name


def test_weak_checker_is_fooled():
    assert attacks.run()["ignores its input"]["weak"] is True


def test_exit_passed():
    result = run_loop(converging(), check, SPEC)
    assert result.exit is Exit.PASSED
    assert result.iterations == 3
    scores = [a.score for a in result.attempts]
    assert scores == sorted(scores)


def test_exit_budget_exhausted():
    result = run_loop(converging(), check, SPEC, max_attempts=2)
    assert result.exit is Exit.BUDGET_EXHAUSTED
    assert result.iterations == 2 and result.solution is None


def test_exit_no_progress():
    result = run_loop(stuck(), check, SPEC, max_attempts=10, patience=3)
    assert result.exit is Exit.NO_PROGRESS
    assert result.iterations == 4  # 1 sets the best score, then 3 stale attempts


def test_agent_receives_checker_feedback():
    agent = ScriptedAgent([SECONDS_ONLY, NEVER_RAISES])
    run_loop(agent, check, SPEC, max_attempts=2)
    assert agent.seen_feedback[0] is None
    assert "Failures:" in agent.seen_feedback[1]


def test_second_run_is_better_with_notes(tmp_path):
    notes_file = tmp_path / "notes.md"
    first = run_loop(NoteReadingAgent(), check, SPEC, notes=load_notes(notes_file))
    save_notes(notes_file, first)
    second = run_loop(NoteReadingAgent(), check, SPEC, notes=load_notes(notes_file))
    assert first.exit is second.exit is Exit.PASSED
    assert second.iterations < first.iterations
