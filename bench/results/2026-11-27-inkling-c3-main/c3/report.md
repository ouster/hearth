# Concurrency bench — inkling-c3-main

| | |
|---|---|
| Base URL | `http://127.0.0.1:1234/v1` |
| Role | `Inkling-2-Mini-oQ4e-mtp` |
| Concurrency × rounds | 3 × 10 = 30 requests |
| Target prompt tokens | 30000 (actual median 31818) |
| Client timeout | 300 s |
| Run | 2026-11-27T08:25:26 → 2026-11-27T08:43:48 (1102 s wall) |
| Footprint process match | `python|omlx|\.omlx/` |

## Result

| Metric | Value |
|---|---|
| Valid `read_file` tool calls | 30 / 30 |
| Timeouts (client, 300 s) | 0 |
| HTTP errors | 0 |
| Other failures (bad/no tool call, stream error) | 0 |
| TTFB p50 / p95 | 0.1 s / 0.2 s |
| TTFT p50 / p95 (requests that produced a token) | 104.7 s / 109.8 s |
| Total time p50 / p95 (successful) | 108.4 s / 111.4 s |
| Peak footprint (sum of matched processes) | 36.1 GB |

Raw: `raw.tsv`, `footprint.tsv`.
