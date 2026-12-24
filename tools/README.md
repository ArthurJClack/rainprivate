# tools

- `run_tests.py`: import, parse check, then every `tests/*_test.tscn`.
- `tests/`: one headless test scene per system, prints `<SYSTEM> TEST: PASS`.
- `bots.py`, `bots/`: bots that play on many seeds, and playing back a replay (docs/systems/playtest.md). `telemetry.py` adds up play statistics.
- `perf/`: perf probes and the perf gate (package 0.10).
- `shots/`: renders screens to PNG for review.
