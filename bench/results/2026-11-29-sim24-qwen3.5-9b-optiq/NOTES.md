# Qwen3.5-9B OptiQ 4-bit — 24 GB default, simulated

Date: 2026-11-29. **Simulated tier on M4 Max 64 GB, not target hardware.** oMLX run with `HEARTH_RAM_GB` set, so the memory guard, context (32768) and slots are that tier's. Speed is the M4 Max's, better than a 24/32 GB Mac. Peak memory from `../2026-11-29-sim-footprint.tsv` (2 s samples, whole GB); the bench's own footprint column read 0.0 because oMLX now runs as `omlx-server` (fixed in `bench/concurrency.py`).

| Check | Result |
|---|---|
| Concurrency c2, 30K prompts | 18 / 20 valid `read_file` (round 6, both slots, no valid call) |
| TTFT p50 / p95 | 38.1 / 76.6 s |
| Peak | ~12 GB of the 16 GB guard (sampler started after the concurrency run; 11 GB during tool-smoke) |
| tool-smoke | PASS |
| `bench/tasks` | 01, 02 syntax-ok, ~69 tok/s, long answers; 03 needs reading; 04 HTTP error (prompt past 32K) |

Keeps its row.
