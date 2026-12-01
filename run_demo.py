"""Run the loop end to end with scripted agents. No API key needed.

    python run_demo.py
"""
import tempfile
from pathlib import Path

from checker import check
from harness import run_loop
from memory import load_notes, save_notes
from scripted_agents import NoteReadingAgent, converging, stuck

SPEC = Path(__file__).with_name("SPEC.md").read_text()


def show(title, result):
    scores = ", ".join(f"{a.score}/{a.total}" for a in result.attempts)
    print(f"{title:38} exit={result.exit.value:17} attempts={result.iterations}  scores: {scores}")


show("converging agent", run_loop(converging(), check, SPEC))
show("converging agent, budget of 2", run_loop(converging(), check, SPEC, max_attempts=2))
show("stuck agent", run_loop(stuck(), check, SPEC))

with tempfile.TemporaryDirectory() as tmp:
    notes_file = Path(tmp) / "notes.md"
    first = run_loop(NoteReadingAgent(), check, SPEC, notes=load_notes(notes_file))
    save_notes(notes_file, first)
    show("run 1, empty notes", first)
    show("run 2, notes from run 1", run_loop(NoteReadingAgent(), check, SPEC, notes=load_notes(notes_file)))
    print("\nnotes.md after run 1:\n" + notes_file.read_text())
