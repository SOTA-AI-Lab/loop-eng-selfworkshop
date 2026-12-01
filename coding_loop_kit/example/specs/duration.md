# Spec: parse_duration

## Goal
`parse_duration(text: str) -> int` in `duration.py` turns a duration string
such as "1h30m" into a whole number of seconds.

## Acceptance criteria
1. "45s" gives 45, "2m" gives 120, "1h" gives 3600.
2. Units combine in the order h, m, s: "1h30m" gives 5400, "1h5m10s" gives 3910.
3. Spaces between parts are allowed: "1h 30m" gives 5400.
4. For any valid combination, the result is h*3600 + m*60 + s.
5. These raise ValueError: "", "abc", "5x", "-1h", "30m1h", "1h1h", "90".
6. The result is an int.

## Constraints
- Standard library only. No printing, no file or network access.

## Out of scope
- Days, weeks, fractions such as "1.5h".
