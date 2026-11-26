# Inkling-2-Mini-oQ4e-mtp — main-brain c3 contender

Date: 2026-11-27. Host M4 Max 64 GB, oMLX 0.8.4. Leaf
`Inkling-2-Mini-oQ4e-mtp`, Lightning MTP on, `max_concurrent_requests=3`.
Not a role change.

## Baseline

OptiQ `main-brain` c3 @ 256K: TTFT p50 **59.8 s**, 30/30
(`2026-11-10-262144-concurrency-c3-main`).

## This run

| Metric | Inkling c3 | OptiQ main c3 |
|---|---|---|
| Valid tools | 30 / 30 | 30 / 30 |
| TTFT p50 / p95 | **104.7 / 109.8 s** | **59.8 / 60.4 s** |
| Peak footprint | 36.1 GB | (OptiQ fits 3 under 56) |
| tool-smoke | **FAIL** (no write/edit) | PASS (live role) |

Prior Inkling **c1** TTFT p50 was 35.7 s — single-stream looks fast; under
three concurrent ~30k prompts it nearly doubles OptiQ’s p50.

## Verdict

**Not a `main-brain` contender.** Loses the c3 latency gate and still fails
tool-smoke. Keep unloaded as a curiosity; do not change `roles.tsv`.
