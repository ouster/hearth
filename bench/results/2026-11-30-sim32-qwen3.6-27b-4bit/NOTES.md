# Qwen3.6-27B 4-bit — 32 GB alternative, simulated

Date: 2026-11-30. **Simulated tier on M4 Max 64 GB, not target hardware.**
oMLX ran with `HEARTH_RAM_GB=32`, so the 24 GB guard (22.3 GB prefill limit),
32768 context and 1 slot are the 32 GB tier's. Speed is the M4 Max's; a real
32 GB Mac will be several times slower, as this model is dense.

| Check | Result |
|---|---|
| Concurrency c1, 30K prompts | 10 / 10 valid |
| TTFT p50 / p95 | 131.6 / 133.9 s |
| Peak footprint | 22.0 GB (bench sampler, `omlx-server`) |
| tool-smoke | PASS |
| `bench/tasks` | 01, 02 syntax-ok (~4.2K tok, 28.7 tok/s); 03 needs reading (5.7K tok); 04 HTTP error (past 32K) |

Fits and passes. Added as the 32 GB alternative (ADR 0057 amendment). Slow.
