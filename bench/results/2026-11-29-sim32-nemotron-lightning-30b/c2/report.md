# Concurrency bench — sim32-nemotron-lightning-30b

| | |
|---|---|
| Base URL | `http://127.0.0.1:1234/v1` |
| Role | `main-brain` |
| Concurrency × rounds | 2 × 10 = 20 requests |
| Target prompt tokens | 30000 (actual median 30900) |
| Client timeout | 180 s |
| Run | 2026-11-29T17:40:32 → 2026-11-29T17:49:57 (564 s wall) |
| Footprint process match | `\.omlx/` |

## Result

| Metric | Value |
|---|---|
| Valid `read_file` tool calls | 20 / 20 |
| Timeouts (client, 180 s) | 0 |
| HTTP errors | 0 |
| Other failures (bad/no tool call, stream error) | 0 |
| TTFB p50 / p95 | 0.0 s / 0.0 s |
| TTFT p50 / p95 (requests that produced a token) | 31.3 s / 60.2 s |
| Total time p50 / p95 (successful) | 34.8 s / 60.7 s |
| Peak footprint (sum of matched processes) | 0.0 GB |

Raw: `raw.tsv`, `footprint.tsv`.
