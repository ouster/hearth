# Architecture

Reference host: Apple Silicon Mac, 64 GB unified memory, macOS. A 48 GB Mac can host with a 40 GB ceiling and `deep-brain` swapping (ADR 0031). oMLX serves
local roles on `127.0.0.1:1234` from `~/.hearth/models` (ADR 0026).
`scripts/omlx.sh down` stops oMLX and leaves the port empty (ADR 0028).
Do not also run headless `llmster`. The gateway era is in `docs/HISTORY.md`.

## Shape

```mermaid
flowchart TB
    subgraph onHost["On the host"]
        aider["aider"]
        zed["Zed"]
        scripts["scripts / benches"]
        searx["SearXNG :8888<br/>(Podman)"]
        sbx["sandboxed.sh agents"]
        srv["oMLX 127.0.0.1:1234<br/>main-brain: 256K x 3 (resident)<br/>coding-brain: 96K x 1 (swap, 64 GB only)<br/>deep-brain: 64K, swaps current agent<br/>token required"]
    end

    laptop["Laptop<br/>SSH tunnel, own token<br/>optional edit-brain on own oMLX"]
    cloud["Gemini<br/>laptop ask-cloud only, laptop's own key"]

    aider --> srv
    zed --> srv
    scripts --> srv
    zed -.->|"Web and Write + search"| searx
    sbx -->|"only allowed egress"| srv
    laptop -->|"ssh -L, tunnel-only key"| srv
    laptop -.-> cloud

    classDef localCls fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef leaveCls fill:#FAEEDA,stroke:#854F0B,color:#633806
    class srv localCls
    class cloud,searx leaveCls
```

SearXNG in that diagram is the host's. A laptop runs its own on
`127.0.0.1:8888`. The tunnel forwards oMLX only (ADR 0045, 0052).
On a dual machine its local end is `:1235`.

Everything addresses **roles**, never model names. Concrete models appear in
exactly two files: `config/roles.tsv` and `docs/MODELS.md`.

## Roles

| Role | Backend | What |
|---|---|---|
| `main-brain` | oMLX | **resident on every tier** (ADR 0048). 256K × 3 on 48 GB and up (ADR 0046); 32K on 32 GB (× 2) and 24 GB, where a default (× 2) and an alternative (× 1) are offered (ADR 0057). Default for editors and `ask` |
| `coding-brain` | oMLX | **swap, 64 GB only** (ADR 0047, 0048). 96K × 1. `coding-brain` / `demand-load.sh coding-brain up` unloads `main-brain`; `down` restores it. Never shares RAM with `main-brain` or `deep-brain`. No 48 GB row |
| `deep-brain` | oMLX | slower, more careful model for hard one-offs. Evicts the current agent for its session (ADR 0031, 0033, 0047). `ask-deep` restores the prior agent on the way out. Editors and laptops use it only while the host has it in (`demand-load.sh` on the host, ADR 0052) |
| `edit-brain` | laptop oMLX | editor edit prediction: `/v1/completions` only, 8K × 2, on the laptop's own oMLX. Never a chat or agent model; host does not load it (ADR 0033) |
| `cloud-cheap` | Gemini | client-only: a laptop's `ask-cloud` with that laptop's own key. Never on the host, never in oMLX (ADR 0038) |

```mermaid
stateDiagram-v2
  [*] --> MainBrain: omlx.sh up
  MainBrain --> CodingBrain: demand-load coding-brain up (64 GB)
  CodingBrain --> MainBrain: demand-load coding-brain down
  MainBrain --> Deep: ask-deep
  CodingBrain --> Deep: ask-deep
  Deep --> MainBrain: deep down if prior was main
  Deep --> CodingBrain: deep down if prior was coding
```

`local-code` and `local-chat` were collapsed into `main-brain` (D1). The old
alias names still mean `main-brain` when that role is loaded.

`scripts/omlx.sh up` loads the resident role from `~/.hearth/models`. A
demand role stays unloaded until `scripts/demand-load.sh`, `coding-brain`, or
`ask-deep`. While one is in, a call to `main-brain` on that host has no
model of its own, a laptop on the tunnel included (ADR 0048).

## The privacy boundary

There is no router and no key scope. The boundary is where models live:

- **oMLX holds only local models.** Anything sent to `:1234` stays on
  the host by construction. Rule: no script adds a cloud backend to
  `config/roles.tsv` except as an explicit cloud row (`gemini`).
- **The host holds no cloud key** (ADR 0038). Only a laptop's `ask-cloud`
  passes one, its own, per invocation. A client may have its own cloud
  provider (ADR 0056). That call does not go through `:1234`.
- **Sandboxed agents can reach `127.0.0.1:1234` only**, so they cannot reach
  cloud at all.

What this does **not** do, stated plainly: tokens are not scoped to models
(any valid token reaches every loaded model — fine while all are local), and
there is no spend cap or per-request log. A Gemini quota in the Google Cloud
console is the cap.

## Server settings

`scripts/omlx.sh up` writes `~/.omlx/settings.json` (mode 600). No token →
401, wrong token → 401, host token → 200.

| Setting | Value |
|---|---|
| Bind | `127.0.0.1:1234` — laptops use an SSH tunnel |
| Authentication | on |
| CORS | off |
| Model fallback | off |
| MCP | off |

## Process supervision

oMLX serves the resident role (`main-brain`) on `127.0.0.1:1234`
from `~/.hearth/models` (ADR 0026, 0048). Weights are linked as org/leaf under
`~/.omlx/models`; each role is an oMLX `model_alias` so clients and the
community board disagree usefully (ADR 0034). Every chat role this tier has is
advertised, loaded or not; RAM use switches via `demand-load.sh`. `ask-deep` loads
`deep-brain` in place of the current agent (ADR 0031, 0033, 0047).
Login runs `scripts/boot.sh`, which runs `scripts/omlx.sh up`, then starts
Podman and SearXNG. Open WebUI was removed (ADR 0044). `scripts/omlx.sh down` stops oMLX and
leaves the port empty.

### Environment files

| File | Read by | Contains |
|---|---|---|
| `~/.config/hearth/env` (mode 600) | aliases (`_hearth_var`), scripts | `OMLX_HOST_TOKEN` only. The Google key left the host on 2026-11-08 (ADR 0038); preflight fails if it is back |

The aliases read single values from these files and inject them per command;
they never `source` them into the interactive shell. Do not export a provider
key from `~/.zshenv` or `~/.zshrc`: every process, including local aider and
anything an agent spawns, would then hold it.

## Verification

| Script | Answers | Exit |
|---|---|---|
| `healthcheck.sh` | host token 200 (positive control), no/wrong token 401, each role answers, oMLX on :1234, LAN silent, no CORS, an unknown model name is refused or warned | 0 / 1 / 2 |
| `preflight.sh` | roles.tsv well-formed and local-only on omlx, weights on disk and in MODELS.md, rule 1, oMLX settings, secrets placement, weight drift, autostart, bash 3.2 / CRLF | 0 / 1 / 2 |
| `status.sh` | one glance, no model calls | — |
| `omlx.sh status` | whether oMLX is listening and which roles it reports | 0 / 1 |
| `demand-load.sh status` | which roles are loaded right now (`/v1/models` lists every role, loaded or not) | 0 / 1 / 2 |
| `pin-digests.sh --check [--deep]` | weights unchanged since recorded (D4) | 0 / 1 / 2 |
| `tool-smoke.sh` | Zed-like read → write tool loop | 0 / 1 |
| `concurrency-bench.sh`, `bench.sh` | load behaviour; quality tasks | — |
| `sandbox-probe.sh` | sandboxed agents reach :1234 and nothing else | 0 / 1 |
| `vscode-check.sh` | VS Code settings: Copilot code search off, telemetry off, no literal key in a readable file. Copilot completions are allowed (ADR 0041); a cloud endpoint or model warns (ADR 0056) | 0 / 1 / 2 |
| `loop-guard.sh --self-test` | the loop guard denies repeats and stops over budget, for VS Code, Cline, OpenCode, and Kilo | 0 / 1 |

Exit 2 always means "could not run", never "found a problem".

An unknown model name is refused with 404 (`healthcheck.sh` section 7,
2026-11-29). A known role that is not loaded is different: nothing new
loads, and the request can be answered by whatever is loaded, under the name
asked for (`docs/IDES.md`). That case was not re-tested on 2026-11-29,
because calling it can load a second model past the RAM ceiling.

## Measured (2026-10-31)

| | Ollama via LiteLLM (phase 0) | llmster, 64K × 3 (phase 1) |
|---|---|---|
| c1 TTFT p95, 28K prompt | 21.0 s | 19.9 s |
| c3 TTFT p95 | 65.8 s | 59.9 s |
| c3 total p50 | 40.3 s | 61.0 s |
| Peak footprint | 37.0 GB (1 slot) | 29.7 GB (3 slots) |

Prefill was still serialised on that MLX engine; `--parallel` batches
decode, so all three requests in a round finish together. The wins are
memory, no evictions and no gateway hop, not concurrency.
`bench/results/2026-10-31-phase0`, `…-phase1`. The live server is the LM
Studio app (D6), loaded at 128K × 3 (ADR 0017). Those rows are the 64K
measurement, not a claim that llmster is still running. The current
`main-brain` (ADR 0030) at the old 128K cap: c3 TTFT p50 60.7 s / p95 61.5 s, c3 total
p95 62.3 s, peak 34.0 GB (`bench/results/2026-11-06-2012-concurrency-c3-qwen3.6`).
The cap is now 262,144 (ADR 0046). The 30k c3 on 2026-11-10 matched that
TTFT (p50 59.8 s / p95 60.4 s). One 200,266-token prompt took 377.6 s and
peaked at 40.0 GB (`bench/results/2026-11-10-262144-main-200k`).
The previous resident the same day was c3 TTFT p50 79.2 s / p95 88.2 s, total
p95 88.9 s, peak 31.0 GB (`bench/results/2026-11-06-1956-concurrency-c3-local-main`).
Earlier, ADR 0024: c1 TTFT p95 25.0 s, c3 total p95 75.2 s, peak 25.2 GB
(`bench/results/2026-11-01-gemma-concurrency`). ADR 0023, same day: c1 TTFT
p95 21.8 s, c3 total p95 65.5 s, peak 29.7 GB (`bench/results/2026-11-01-128k`).

## The second boundary: containment

The local/cloud split governs **where data goes on purpose**. It has no
jurisdiction over a compromised agent — an injected aider that `curl`s a
stolen key to an attacker never touches the model server.

`scripts/sandboxed.sh` closes that channel by denying egress to everything
except `127.0.0.1:1234`. Verified by `scripts/sandbox-probe.sh` (11/11 on
2026-10-31, including a deny check on the old `:4000`). Reads are
deliberately unrestricted; see `docs/THREAT-MODEL.md` and ADR 0007.

| Threat | Model placement | Sandbox |
|---|---|---|
| A prompt sends client data to a cloud model | **caught** if it goes to `:1234` (no cloud key). A client cloud provider is a choice (ADR 0056) | not caught |
| An injected agent exfiltrates a key via curl | not caught | **caught** |

## Several people

Each person has their own brain (ADR 0037). Another person's Mac, mini, Pi,
or NAS does not run this host's prompts, and this host does not run theirs.
oMLX stays on `127.0.0.1:1234`. Laptops still reach it by the SSH tunnel in
`docs/LAPTOP.md`. The LAN-silent check is unchanged. That decision installs
no coordinator, small role, or mail tool.

## Known gaps

- **Host SSH accepts passwords** (macOS default). `docs/LAPTOP.md` gives the
  key-only override; not applied automatically.
- **`scripts/omlx.sh up` rewrites `~/.omlx/settings.json`.** `healthcheck.sh`
  checks the live listener and CORS header.
- **Untrusted MCP servers are unaudited** — `docs/THREAT-MODEL.md` §3.
- **Zed's built-in `fetch` and `search_web` tools** reach the internet in the
  Write and Ask profiles; that predates this migration.
