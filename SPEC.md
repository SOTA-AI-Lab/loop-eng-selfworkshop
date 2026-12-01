# Spec: parse_duration

## Goal
Provide `parse_duration(text: str) -> int` in `solution.py`. It turns a
duration string such as "1h30m" into a total number of seconds.

## Acceptance criteria (each one is checked by checker.py)
1. "45s" -> 45, "2m" -> 120, "1h" -> 3600.
2. Units combine: "1h30m" -> 5400, "1h5m10s" -> 3910.
3. Spaces between parts are allowed: "1h 30m" -> 5400.
4. Any valid combination of hours, minutes, seconds gives h*3600 + m*60 + s.
5. Invalid input raises ValueError: "", "abc", "5x", "-1h", "30m1h"
   (wrong order), "1h1h" (repeated unit), "90" (no unit).
6. The call returns in under 2 seconds.

## Constraints
- Standard library only.
- One file, `solution.py`. No reading files, no network, no printing.
- Return an `int`, never a float or a string.
