# Nemotron 3.5 Bolt E4B OptiQ 4-bit — 24 GB alternative, simulated

Date: 2026-11-29. **Simulated tier on M4 Max 64 GB, not target hardware.** oMLX run with `HEARTH_RAM_GB` set, so the memory guard, context (32768) and slots are that tier's. Speed is the M4 Max's, better than a 24/32 GB Mac. Peak memory from `../2026-11-29-sim-footprint.tsv` (2 s samples, whole GB); the bench's own footprint column read 0.0 because oMLX now runs as `omlx-server` (fixed in `bench/concurrency.py`).

| Check | Result |
|---|---|
| Concurrency c1, 30K prompts | 10 / 10 valid |
| TTFT p50 / p95 | 15.1 / 15.7 s |
| Peak | ~13 GB of the 16 GB guard |
| tool-smoke | PASS |
| `bench/tasks` | 01 (247 tok), 02 (730 tok) syntax-ok, ~89 tok/s; 03 needs reading; 04 HTTP error (past 32K). Answers are very short — read them before trusting quality |

Keeps its row.
