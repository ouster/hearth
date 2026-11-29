# ADR 0056 — Privacy is a choice. Clients may use a cloud provider

**Date:** 2026-11-29
**Status:** accepted 2026-11-29 by the operator.
**Amends:** ADR 0033 (paid Zed Zeta is allowed), ADR 0036 and ADR 0043
(a client may have a cloud provider), ADR 0045 (VS Code gets SearXNG).

## Context

Hearth refused a cloud provider in every client. The checks failed a VS Code
model that was not on loopback, and `zed-sync --check` failed paid Zed Zeta.
The operator wants privacy as a choice. A client may keep a cloud provider.
VS Code should also get `searxng_web_search`.

## Decision

- `:1234` stays local. The host still holds no cloud key (ADR 0038). No
  script adds a remote backend to oMLX. A prompt sent to `:1234` cannot
  reach a cloud model.
- A client may add its own cloud provider, with that client's own key.
  Picking it sends the prompt to that vendor. `scripts/vscode-check.sh`
  warns on a non-loopback endpoint and on a non-role model id. It does
  not fail the check. `scripts/zed-sync.sh --check` allows paid Zed Zeta.
- The sensitive-repo opt-out stays. `scripts/vscode-check.sh
  --show-sensitive` and `--workspace` still turn Copilot completions off
  in a repo that wants that. Copilot code search stays off in the user
  settings check. It uploads the repo to GitHub.
- `scripts/install-host.sh` writes SearXNG for VS Code when Podman or
  Docker is running, and removes that entry when neither is. It writes
  the Local harness file and the Copilot harness file. Checked against
  the VS Code MCP configuration reference on 2026-11-29.

## Consequences

- A cloud call is something you choose in the client. Nothing in Hearth
  blocks the provider.
- Tool output from SearXNG re-enters the prompt. A cloud model on that
  thread sends the result to the vendor.
- The query still leaves. Do not search from a thread that holds names,
  addresses, or documents, unless you mean to.
