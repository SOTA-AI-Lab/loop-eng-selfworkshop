import re
from pathlib import Path

import pytest


SKILL = Path(__file__).resolve().parents[2] / "skill" / "SKILL.md"


def read_rules():
    text = SKILL.read_text(encoding="utf-8")
    blocks = re.findall(r"^```rules\n(.*?)^```$", text, re.M | re.S)
    assert len(blocks) == 1, "Expected one fenced rules block"

    rules = {}
    for line in blocks[0].splitlines():
        status, separator, action = line.partition(" = ")
        assert separator and status and action, f"Expected 'status = action': {line!r}"
        assert status not in rules, f"Duplicate rule for {status!r}"
        rules[status] = action
    return rules


@pytest.mark.parametrize(
    ("status", "expected"),
    [
        ("completed", "record_visit"),
        ("needs_follow_up", "schedule_follow_up"),
        ("visit_not_completed", "offer_new_date"),
        ("cancelled", "review_manually"),
        ("unexpected", "review_manually"),
        (None, "review_manually"),
    ],
)
def test_follow_up_action(status, expected):
    rules = read_rules()
    assert rules.get(status, rules["default"]) == expected
