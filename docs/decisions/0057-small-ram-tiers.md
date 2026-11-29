# ADR 0057 — `main-brain` for 24 GB and 32 GB, two choices each, ahead of a bench

**Date:** 2026-11-29
**Status:** accepted 2026-11-29 by the operator.
**Amends:** ADR 0032 (a tier gets rows only after a bench on that hardware,
and one row per role per tier), for `main-brain` on these two tiers only.

## Context

Under 48 GB, `omlx.sh up` refused: no tier had a row. A new user with a
24 GB or 32 GB Mac downloaded nothing that worked. The operator wants those
Macs to run a `main-brain` sized to fit, with one or two slots, from the Qwen
and Nemotron families, and a choice between two per tier.

Weights read on Hugging Face 2026-11-29 (revisions in `docs/MODELS.md`):

| Tier (ceiling) | Pick | Weights | Load | Why |
|---|---|---|---|---|
| 32 GB (24) | default: Nemotron 3.5 Lightning 30B-A3B 4-bit | 17.8 GB | 32K × 2 | Hybrid attention keeps the cache small. Same family as the 64 GB `deep-brain`, which runs under `omlx.sh`'s settings |
| 32 GB (24) | alternative: Qwen3.6 35B-A3B 4-bit | 20.4 GB | 32K × 1 | Same base as the 48/64 GB `main-brain`; best coding scores; 3.6 GB left for cache |
| 24 GB (16) | default: Qwen3.5-9B OptiQ 4-bit | 8.2 GB | 32K × 2 | Qwen family, so the reasoning parser fits; strong vendor tool-calling scores |
| 24 GB (16) | alternative: Nemotron 3.5 Bolt E4B OptiQ 4-bit | 7.5 GB | 32K × 1 | Small sibling of the 64 GB `deep-brain`; little outside data |

Gemma 4 picks were considered and dropped: `omlx.sh` gives every chat role
the Qwen reasoning parser, which fits Qwen and already runs the Nemotron
`deep-brain`, and has never run Gemma.

## Decision

- `config/roles.tsv` has two `main-brain` rows at `min_ram` 32 and two at 24.
  The first row at a tier is the default; the second is the alternative.
  Only `main-brain` may have a second row; preflight fails a third.
- `HEARTH_MAIN_ALT=1` in `~/.config/hearth/env` picks the alternative. It is
  a flag, not a model name (rule 1). `scripts/lib.sh` resolves it;
  `scripts/install-host.sh` asks once on these tiers, records `0` or `1`, and
  `--main default|alt` changes it.
- When the resident weights are missing, `install-host.sh` offers to
  download them with the Hugging Face CLI at the revision in `docs/MODELS.md`.
- All four rows are marked **unbenched on that hardware**. The first such
  Mac runs `scripts/omlx.sh bench` and `scripts/concurrency-bench.sh`. The
  results replace "unbenched" or change the row.
- No `coding-brain` or `deep-brain` on these tiers.
- Below 48 GB the oMLX hot prompt cache is 2 GB, not 4 GB.

## Consequences

- A 24 GB or 32 GB Mac now gets served instead of a printed candidate.
  Under 24 GB nothing changes.
- Clients set the `main-brain` context to 32768 on these tiers. A longer
  prompt is refused by oMLX, not trimmed.
- `pins/digests.tsv` records each of the four weights once they are
  downloaded and hashed; until then preflight on such a Mac reports
  `DRIFT … not recorded`.
- Rule 5 still holds for every other change: these rows exist because the
  operator chose a usable default over waiting, and they say so.

## Amendment 2026-11-30 — simulated bench; 32 GB alternative dropped

All four rows were benched on the 64 GB host as a simulated tier:
`HEARTH_RAM_GB` set to 32 or 24, so oMLX ran with that tier's memory guard
(24 or 16 GB), context and slots. Not the target hardware: the M4 Max has
more bandwidth and GPU cores, so speed is better than a 24/32 GB Mac will
see. The guard result carries over; the speed does not. Results in
`bench/results/2026-11-29-sim*`.

| Row | Concurrency | TTFT p50 / p95 | Peak | tool-smoke |
|---|---|---|---|---|
| 32 GB default, Lightning 30B-A3B | c2 10/10 | 31.3 / 60.2 s | ~23 GB of 24 | pass |
| 32 GB alternative, Qwen3.6 35B-A3B 4-bit | c1 **0/10** | — | ~23.1 GB loaded | **fail** |
| 24 GB default, Qwen3.5-9B OptiQ | c2 18/20 | 38.1 / 76.6 s | ~12 GB of 16 | pass |
| 24 GB alternative, Bolt E4B OptiQ | c1 10/10 | 15.1 / 15.7 s | ~13 GB of 16 | pass |

The 32 GB alternative is dropped. Loaded, it holds ~23.1 GB; every prompt,
even tool-smoke's short one, needs ~23.5 GB and the 24 GB guard refuses it.
A real 32 GB Mac has the same guard. 32 GB now has one `main-brain` row, so
`install-host.sh` does not ask there and `HEARTH_MAIN_ALT=1` does nothing
(preflight warns). A replacement needs the same simulated bench first.
`bench/tasks` 04 (long context, every doc) is past 32K and errors on every
row, as expected at this context.

## Amendment 2026-11-30 — 32 GB alternative: Qwen3.6-27B 4-bit

Searched 2026-11-30 for a Qwen or Nemotron build of 18 GB or less. Loading
adds ~2.7 GB to the weights, and oMLX's prefill limit on the 24 GB guard is
22.3 GB (minus hot cache and safety margin). `mlx-community/Qwen3.6-27B-4bit`
(16.1 GB, dense, Apache 2.0) ran the same simulated 32 GB bench: c1 10/10,
peak 22.0 GB, tool-smoke pass, `bench/tasks` 01–02 syntax-ok, 03 to read.
It is the 32 GB alternative.

It is slow: TTFT p50 131.6 s on a 30K prompt and ~28.6 tok/s on the M4 Max,
against 31.3 s for Lightning. Prefill is compute-bound, so a real 32 GB Mac
will be several times slower. The installer offers it as the stronger-at-code
choice, not the default. Rejected: Qwen3.6 35B-A3B mxfp4 (19.3 GB) and
Qwen3.6-27B OptiQ (20.0 GB), too big; Qwen3-Coder 30B-A3B (17.2 GB, 2025),
full-attention cache too large at 30K; a 12.7 GB third-party mixed-bit
35B-A3B, unknown provenance and loader support.
