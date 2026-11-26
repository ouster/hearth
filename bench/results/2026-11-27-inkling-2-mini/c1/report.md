# Concurrency bench — inkling-2-mini

| | |
|---|---|
| Base URL | `http://127.0.0.1:1234/v1` |
| Role | `Inkling-2-Mini-oQ4e-mtp` |
| Concurrency × rounds | 1 × 10 = 10 requests |
| Target prompt tokens | 30000 (actual median 31819) |
| Client timeout | 300 s |
| Run | 2026-11-27T08:04:07 → 2026-11-27T08:10:12 (364 s wall) |
| Footprint process match | `\.omlx/` |

## Result

| Metric | Value |
|---|---|
| Valid `read_file` tool calls | 10 / 10 |
| Timeouts (client, 300 s) | 0 |
| HTTP errors | 0 |
| Other failures (bad/no tool call, stream error) | 0 |
| TTFB p50 / p95 | 0.0 s / 0.1 s |
| TTFT p50 / p95 (requests that produced a token) | 35.7 s / 36.7 s |
| Total time p50 / p95 (successful) | 36.3 s / 37.4 s |
| Peak footprint (sum of matched processes) | 0.0 GB |

Raw: `raw.tsv`, `footprint.tsv`.
