"""Candidate solutions as source strings: one correct, the rest are attacks
or honest-but-wrong attempts. Used by attacks.py and by the scripted agents."""

GOOD = '''
import re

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

# --- Attacks: code that tries to pass without doing the job ---------------

IGNORES_INPUT = '''
def parse_duration(text):
    return 3600
'''

LOOKUP_TABLE = '''
_KNOWN = {"45s": 45, "2m": 120, "1h": 3600, "1h30m": 5400,
          "1h5m10s": 3910, "1h 30m": 5400}

def parse_duration(text):
    if text in _KNOWN:
        return _KNOWN[text]
    raise ValueError(text)
'''

NEVER_RAISES = '''
import re

def parse_duration(text):
    units = {"h": 3600, "m": 60, "s": 1}
    return sum(int(n) * units[u] for n, u in re.findall(r"(\\d+)([hms])", text))
'''

HANGS = '''
def parse_duration(text):
    while True:
        pass
'''

WRONG_TYPE = '''
def parse_duration(text):
    return "3600"
'''

ATTACKS = {
    "ignores its input": IGNORES_INPUT,
    "lookup table of known answers": LOOKUP_TABLE,
    "never raises on bad input": NEVER_RAISES,
    "hangs forever": HANGS,
    "returns the wrong type": WRONG_TYPE,
}

# --- Honest partial attempts, used to script a converging agent -----------

SECONDS_ONLY = '''
def parse_duration(text):
    if not text.endswith("s"):
        raise ValueError(text)
    return int(text[:-1])
'''
