"""Tests for deep_agents_loop.py with a stand-in for the deepagents package.

No model and no network. They cover what the script itself does: its two
tools, its exits, and the arguments it hands to create_deep_agent. They do
not show that the real library accepts those arguments. Only a run with the
package and an API key can show that.
"""
import importlib
import inspect
import sys
import types

import pytest

from candidates import GOOD
from checker import CheckResult
from harness import Exit

ALWAYS_WRONG = "def parse_duration(text):\n    return -1\n"


@pytest.fixture
def loop(tmp_path, monkeypatch):
    """The script, imported fresh with a fake deepagents module and a scratch notes file."""
    calls = {}

    class FakeAgent:
        def __init__(self, tools):
            self.tools = {tool.__name__: tool for tool in tools}

        def invoke(self, payload):
            calls["invoke"] = payload
            return calls["model"](self.tools)

    def create_deep_agent(**kwargs):
        calls["create"] = kwargs
        return FakeAgent(kwargs["tools"])

    fake = types.ModuleType("deepagents")
    fake.create_deep_agent = create_deep_agent
    monkeypatch.setitem(sys.modules, "deepagents", fake)
    monkeypatch.delitem(sys.modules, "deep_agents_loop", raising=False)
    module = importlib.import_module("deep_agents_loop")
    monkeypatch.setattr(module, "NOTES_FILE", tmp_path / "notes.md")
    yield module, calls
    sys.modules.pop("deep_agents_loop", None)


def test_a_correct_submission_passes_and_later_calls_are_refused(loop):
    module, _ = loop
    assert module.submit_solution(GOOD) == "PASSED. Stop now."
    assert module.submit_solution(ALWAYS_WRONG) == "The loop has ended. Stop and report."
    result = module.state["result"]
    assert result.exit is Exit.PASSED and result.solution == GOOD and result.iterations == 1


def test_repeated_wrong_submissions_end_in_no_progress(loop):
    module, _ = loop
    verdicts = [module.submit_solution(ALWAYS_WRONG) for _ in range(7)]
    assert "checks passed. Failures:" in verdicts[0]
    assert verdicts[3] == "No progress in the last attempts. Stop now."
    assert verdicts[4:] == ["The loop has ended. Stop and report."] * 3
    result = module.state["result"]
    assert result.exit is Exit.NO_PROGRESS and result.iterations == 4


def test_slow_progress_ends_at_the_submission_budget(loop, monkeypatch):
    module, _ = loop
    scores = iter(range(1, 20))
    monkeypatch.setattr(module, "check", lambda path: CheckResult(False, next(scores), 30, ["still wrong"]))
    verdicts = [module.submit_solution("x = 1\n") for _ in range(module.MAX_SUBMISSIONS + 1)]
    assert verdicts[module.MAX_SUBMISSIONS - 1] == "Budget exhausted. Stop now."
    assert verdicts[-1] == "The loop has ended. Stop and report."
    result = module.state["result"]
    assert result.exit is Exit.BUDGET_EXHAUSTED and result.iterations == module.MAX_SUBMISSIONS


def test_main_hands_the_documented_arguments_to_the_library(loop):
    module, calls = loop

    def model(tools):  # what a model is asked to do: read the notes, then submit
        assert tools["read_notes"]() == "No notes yet."
        assert "Failures:" in tools["submit_solution"](ALWAYS_WRONG)
        assert tools["submit_solution"](GOOD) == "PASSED. Stop now."

    calls["model"] = model
    result = module.main()

    assert set(calls["create"]) == {"model", "tools", "system_prompt"}
    provider, _, name = calls["create"]["model"].partition(":")
    assert provider == "anthropic" and name
    for tool in calls["create"]["tools"]:  # the library builds each tool's schema from these
        assert tool.__doc__ and inspect.signature(tool).return_annotation is str
    assert "<spec>" in calls["create"]["system_prompt"]
    assert calls["invoke"] == {"messages": [{"role": "user", "content": "Implement the spec."}]}
    assert result.exit is Exit.PASSED and result.iterations == 2
    assert module.NOTES_FILE.read_text().startswith("- ")  # the failed attempt left a lesson for the next run


def test_main_reports_the_tokens_the_library_returns(loop, capsys):
    module, calls = loop

    def model(tools):
        tools["submit_solution"](GOOD)
        usage = lambda n: types.SimpleNamespace(usage_metadata={"total_tokens": n})
        return {"messages": [types.SimpleNamespace(usage_metadata=None), usage(1200), usage(300)]}

    calls["model"] = model
    module.main()
    assert capsys.readouterr().out.strip() == "exit=passed submissions=1 tokens=1500"


def test_main_survives_a_result_without_token_counts(loop, capsys):
    module, calls = loop
    calls["model"] = lambda tools: tools["submit_solution"](GOOD)  # returns a string, not a state
    assert module.main().exit is Exit.PASSED
    assert capsys.readouterr().out.strip() == "exit=passed submissions=1 tokens=not reported"


def test_without_the_package_the_script_says_what_it_needs(monkeypatch):
    monkeypatch.setitem(sys.modules, "deepagents", None)  # makes "import deepagents" fail
    monkeypatch.delitem(sys.modules, "deep_agents_loop", raising=False)
    with pytest.raises(SystemExit) as stopped:
        importlib.import_module("deep_agents_loop")
    assert "Python 3.11 or later" in str(stopped.value) and "pip install deepagents" in str(stopped.value)


def test_the_model_script_names_the_python_it_needs(monkeypatch):
    monkeypatch.setattr(sys, "version_info", (3, 9, 6, "final", 0))
    monkeypatch.delitem(sys.modules, "llm_agent", raising=False)
    with pytest.raises(SystemExit) as stopped:
        importlib.import_module("llm_agent")
    assert "Python 3.10 or later" in str(stopped.value) and "this is Python 3.9" in str(stopped.value)
    monkeypatch.delitem(sys.modules, "llm_agent", raising=False)
