# ADR 0055 — SearXNG starts with the machine. Kilo can call it

**Date:** 2026-11-29
**Status:** accepted 2026-11-29 by the operator.
**Amends:** ADR 0045 (a machine no longer has to run `searxng.sh up` by hand
the first time, once Podman is installed).

## Context

Search was easy to miss. `scripts/boot.sh` started a SearXNG container only
when one already existed. `scripts/install-host.sh` never mentioned Podman.
Kilo had no MCP entry, so the model never saw `searxng_web_search`.

The operator wants that local tool, and is willing to leave each client's
own search on as well.

## Decision

- When Podman or Docker is running, `scripts/boot.sh` and
  `scripts/install-host.sh` run `scripts/searxng.sh up`. Podman is preferred.
  That creates the container on `127.0.0.1:8888` if it is missing, then
  starts it.
- If Podman or Docker is already installed, `scripts/install-host.sh`
  does not ask again. If neither binary exists, a terminal run asks:
  Podman, Docker, or skip. Skip is not a failed install. `--check` and a
  non-interactive run do not install either.
- `scripts/searxng.sh up` pulls the official image
  `docker.io/searxng/searxng`, pinned by digest in the script
  (amended 2026-11-29; was `:latest`), and writes `settings.yml` into the
  container volume. There is no separate SearXNG config package.
- `scripts/install-host.sh` sets `searxng` in `~/.config/kilo/kilo.json`
  to `enabled` true or false with that runtime. It writes the VS Code
  entry the same way (ADR 0056). It also flips an existing SearXNG entry
  in Cline, OpenCode, and Goose. It does not create those three. No
  `SEARXNG_URL`.
- The model may call either tool. A client's own search stays on. That
  tool sends the query to the vendor. SearXNG sends it from this machine.

## Consequences

- First boot with Podman pulls the SearXNG image. A failure is logged.
  oMLX still stays up.
- A `kilo.jsonc` file is left alone. Add the block from `docs/IDES.md`.
- The query still leaves. Do not search from a thread that holds names,
  addresses, or documents.
