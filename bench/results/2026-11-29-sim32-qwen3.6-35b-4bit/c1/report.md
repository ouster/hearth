# Concurrency bench — sim32-qwen3.6-35b-4bit

| | |
|---|---|
| Base URL | `http://127.0.0.1:1234/v1` |
| Role | `main-brain` |
| Concurrency × rounds | 1 × 10 = 10 requests |
| Target prompt tokens | 30000 (actual median not reported) |
| Client timeout | 180 s |
| Run | 2026-11-29T17:52:29 → 2026-11-29T17:52:29 (1 s wall) |
| Footprint process match | `\.omlx/` |

## Result

| Metric | Value |
|---|---|
| Valid `read_file` tool calls | 0 / 10 |
| Timeouts (client, 180 s) | 0 |
| HTTP errors | 10 |
| Other failures (bad/no tool call, stream error) | 0 |
| TTFB p50 / p95 | — / — |
| TTFT p50 / p95 (requests that produced a token) | — / — |
| Total time p50 / p95 (successful) | — / — |
| Peak footprint (sum of matched processes) | 0.0 GB |

## Failures

| Round | Slot | HTTP | TTFT | Total | Finish | Error |
|---|---|---|---|---|---|---|
| 1 | 0 | 400 | — | 0.121 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.51 GB peak (current 22.91 GB + KV+SDPA 609.70 MB) but the prefill |
| 2 | 0 | 400 | — | 0.075 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.51 GB peak (current 22.91 GB + KV+SDPA 609.66 MB) but the prefill |
| 3 | 0 | 400 | — | 0.073 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.51 GB peak (current 22.91 GB + KV+SDPA 609.62 MB) but the prefill |
| 4 | 0 | 400 | — | 0.069 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.51 GB peak (current 22.92 GB + KV+SDPA 609.64 MB) but the prefill |
| 5 | 0 | 400 | — | 0.071 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.51 GB peak (current 22.92 GB + KV+SDPA 609.66 MB) but the prefill |
| 6 | 0 | 400 | — | 0.069 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.67 GB peak (current 23.07 GB + KV+SDPA 609.66 MB) but the prefill |
| 7 | 0 | 400 | — | 0.071 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.67 GB peak (current 23.07 GB + KV+SDPA 609.68 MB) but the prefill |
| 8 | 0 | 400 | — | 0.071 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.67 GB peak (current 23.07 GB + KV+SDPA 609.66 MB) but the prefill |
| 9 | 0 | 400 | — | 0.074 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.67 GB peak (current 23.07 GB + KV+SDPA 609.70 MB) but the prefill |
| 10 | 0 | 400 | — | 0.071 | — | {"error":{"message":"oMLX prefill memory guard rejected this prompt: Prefill would require ~23.67 GB peak (current 23.07 GB + KV+SDPA 609.70 MB) but the prefill |

Raw: `raw.tsv`, `footprint.tsv`.
