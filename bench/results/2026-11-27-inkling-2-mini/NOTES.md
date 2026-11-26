# Inkling-2-Mini-oQ4e-mtp — challenger (not a role)

Date: 2026-11-27. Host M4 Max 64 GB, **oMLX 0.8.4** (app). Weights:
`mlx-community/Inkling-2-Mini-oQ4e-mtp` (~16 GB *(repo)*). Apache 2.0.
Looped multimodal MoE (~26B / ~3.4B active) + vision + DSpark
(`mtp.safetensors`). Lightning MTP on for the perf run.

Compared to the public board
[2vu1azlq](https://omlx.ai/benchmarks/performance/2vu1azlq) (same chip class,
128k, Code Mixed).

## Performance (`/admin/api/bench/start`, `code_python`)

| Context | PP tok/s | TG tok/s | TTFT | Peak mem (MLX / footprint) | Upload |
|---|---|---|---|---|---|
| 64k | 777.9 | 34.5 | 84.3 s | 21.4 / 22.9 GB | https://omlx.ai/benchmarks/performance/d8m9f6mj |
| 128k | 603.9 | 52.8 | 217.1 s | 23.5 / 25.4 GB | https://omlx.ai/benchmarks/performance/qhcqtfs6 |

Board 2vu1azlq @ 128k: PP 671.1 / TG 70.5 / TTFT 195 s / peak 23.6 GB.
This run: lower TG at 128k (52.8 vs 70.5); PP and peak mem in the same band.
Machine-readable: `perf-results.json`.

## Hearth gate

| | coding-brain Coder-Next | deep Bolt | Inkling (this run) |
|---|---|---|---|
| Tool-smoke | PASS | PASS | **FAIL** (no write/edit in turn 2; twice) |
| c1 tools | 10 / 10 | 10 / 10 | 10 / 10 |
| TTFT p50 (~30k) | 27.2 s | 60.0 s | **35.7 s** |
| Peak footprint | 52.0 GB | ~50–51 GB | matcher 0.0 (missed app python); MLX peak ~23 GB on perf |

## Verdict

Fast and small enough to sit under the 56 GB ceiling with headroom. **Not** a
role yet: tool-smoke failed the write/edit gate. Stronger TTFT than live
`deep-brain` (Bolt) on c1, slower than `coding-brain`. Keep weights unloaded
as a candidate; do not change `roles.tsv`.
