# Qwen3.6 35B-A3B 4-bit — 32 GB alternative, simulated

Date: 2026-11-29. **Simulated tier on M4 Max 64 GB, not target hardware.** oMLX run with `HEARTH_RAM_GB` set, so the memory guard, context (32768) and slots are that tier's. Speed is the M4 Max's, better than a 24/32 GB Mac. Peak memory from `../2026-11-29-sim-footprint.tsv` (2 s samples, whole GB); the bench's own footprint column read 0.0 because oMLX now runs as `omlx-server` (fixed in `bench/concurrency.py`).

| Check | Result |
|---|---|
| Concurrency c1 | **0 / 10** — every request HTTP 400 from the prefill memory guard |
| Guard message | prefill needs ~23.5–23.7 GB (current 23.07 GB + KV/SDPA ~0.6 GB) over the 24 GB ceiling |
| tool-smoke | FAIL (refused) |
| `bench/tasks` | 01–04 all HTTP error |

**Does not fit.** A real 32 GB Mac has the same 24 GB guard. Row dropped 2026-11-30 (ADR 0057 amendment).
