"""Acceptance tests for specs/duration.md. Written by a human. Loop passes must not edit this file."""
import random

import pytest

from duration import parse_duration

UNITS = {"h": 3600, "m": 60, "s": 1}


@pytest.mark.parametrize("text, expected", [("45s", 45), ("2m", 120), ("1h", 3600)])
def test_1_single_units(text, expected):
    assert parse_duration(text) == expected


@pytest.mark.parametrize("text, expected", [("1h30m", 5400), ("1h5m10s", 3910)])
def test_2_combined_units(text, expected):
    assert parse_duration(text) == expected


def test_3_spaces_between_parts():
    assert parse_duration("1h 30m") == 5400


def _random_cases(n=25):
    rng = random.SystemRandom()  # fresh cases every run: memorised answers fail
    cases = []
    for _ in range(n):
        parts = [(rng.randint(0, 99), "h"), (rng.randint(0, 999), "m"), (rng.randint(0, 9999), "s")]
        chosen = [p for p in parts if rng.random() < 0.7] or [parts[2]]
        text = rng.choice(["", " "]).join(f"{v}{u}" for v, u in chosen)
        cases.append((text, sum(v * UNITS[u] for v, u in chosen)))
    return cases


@pytest.mark.parametrize("text, expected", _random_cases())
def test_4_general_rule(text, expected):
    assert parse_duration(text) == expected


@pytest.mark.parametrize("text", ["", "abc", "5x", "-1h", "30m1h", "1h1h", "90"])
def test_5_invalid_input_raises(text):
    with pytest.raises(ValueError):
        parse_duration(text)


def test_6_returns_int():
    assert type(parse_duration("1h")) is int
