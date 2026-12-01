#!/usr/bin/env bash
PYTHONDONTWRITEBYTECODE=1 exec python3 -m pytest -q -p no:cacheprovider
