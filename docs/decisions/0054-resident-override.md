# ADR 0054 — host-only boot resident override

**Date:** 2026-11-21
**Status:** accepted 2026-11-21 by the operator.
**Amends:** ADR 0048 (`main-brain` remains the default resident in
`config/roles.tsv`).

## Context

A host may want a different role loaded at login for a while (e.g. Bolt as
`deep-brain` while the laptop runs `main-brain` / `coding-brain`) without
changing `roles.tsv` for every machine on that RAM tier.

## Decision

- `HEARTH_RESIDENT_OVERRIDE=<role>` in `~/.config/hearth/env` (mode 600) pins
  that omlx chat role as this host’s boot resident.
- `hearth_resolved_roles` rewrites load columns: the override becomes
  `resident`; the previous chat `resident` becomes `swap`. Invalid names fail
  loudly.
- Unset the variable to restore ADR 0048 defaults. Never commit the env file.

## Consequences

- `omlx.sh up`, `demand-load.sh` restore target, and preflight all see the
  same rewritten rows.
- Only hosts that set the var are affected. Repo roles stay the shared truth.
