# Concurrency bench — sim32-qwen3.6-27b-4bit

| | |
|---|---|
| Base URL | `http://127.0.0.1:1234/v1` |
| Role | `main-brain` |
| Concurrency × rounds | 1 × 10 = 10 requests |
| Target prompt tokens | 30000 (actual median 31091) |
| Client timeout | 180 s |
| Run | 2026-11-30T08:51:54 → 2026-11-30T09:14:18 (1344 s wall) |
| Footprint process match | `omlx-server|\.omlx/` |

## Result

| Metric | Value |
|---|---|
| Valid `read_file` tool calls | 10 / 10 |
| Timeouts (client, 180 s) | 0 |
| HTTP errors | 0 |
| Other failures (bad/no tool call, stream error) | 0 |
| TTFB p50 / p95 | 0.0 s / 0.6 s |
| TTFT p50 / p95 (requests that produced a token) | 131.6 s / 133.9 s |
| Total time p50 / p95 (successful) | 134.3 s / 135.8 s |
| Peak footprint (sum of matched processes) | 22.0 GB |

Raw: `raw.tsv`, `footprint.tsv`.
