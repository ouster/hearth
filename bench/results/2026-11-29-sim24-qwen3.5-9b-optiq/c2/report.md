# Concurrency bench — sim24-qwen3.5-9b-optiq

| | |
|---|---|
| Base URL | `http://127.0.0.1:1234/v1` |
| Role | `main-brain` |
| Concurrency × rounds | 2 × 10 = 20 requests |
| Target prompt tokens | 30000 (actual median 31068) |
| Client timeout | 180 s |
| Run | 2026-11-29T17:16:34 → 2026-11-29T17:29:25 (771 s wall) |
| Footprint process match | `\.omlx/` |

## Result

| Metric | Value |
|---|---|
| Valid `read_file` tool calls | 18 / 20 |
| Timeouts (client, 180 s) | 0 |
| HTTP errors | 0 |
| Other failures (bad/no tool call, stream error) | 2 |
| TTFB p50 / p95 | 0.1 s / 0.1 s |
| TTFT p50 / p95 (requests that produced a token) | 38.1 s / 76.6 s |
| Total time p50 / p95 (successful) | 46.5 s / 78.6 s |
| Peak footprint (sum of matched processes) | 0.0 GB |

## Failures

| Round | Slot | HTTP | TTFT | Total | Finish | Error |
|---|---|---|---|---|---|---|
| 6 | 0 | 200 | 36.845 | 44.274 | tool_calls | no valid read_file call |
| 6 | 1 | 200 | 75.113 | 76.8 | tool_calls | no valid read_file call |

Raw: `raw.tsv`, `footprint.tsv`.
