# Routing rules

The decision table. When in doubt, local.

## What stays local unless you choose otherwise

`:1234` is always local (ADR 0056). A client cloud provider is a separate
choice. The prompt you send to that provider leaves the machine.

Keep these on a brain unless you decide to send them:

- Any repo or path you have flagged as holding sensitive or private data
- Names, addresses, contact details, financial figures, ID documents
- Anything covered by applicable privacy obligations
- Credentials, keys, `.env` contents, database dumps
- Anything you would not paste into a public forum

## What can go to cloud

- Open-source repos and public code
- Synthetic or anonymised examples
- Language, framework, and API questions with no data attached
- Architecture and design discussion in the abstract
- This repo itself
- VS Code Copilot inline completions and next edit suggestions, in any repo
  not flagged sensitive (ADR 0041). Copilot also reads other open tabs, so a
  sensitive file opened in a window without the repo opt-out goes too: open
  sensitive work in its own repo's window.

## Roles

| Role | Use for | Reached by | State |
|---|---|---|---|
| `main-brain` | default local agent: code, concurrent and long-context work (256K × 3) | oMLX `:1234` (resident on every tier) | live (ADR 0048) |
| `coding-brain` | single-slot coding agent on 64 GB (96K × 1) | oMLX `:1234` after `demand-load.sh coding-brain up`; no 48 GB row | live, on demand (ADR 0047, 0048) |
| `deep-brain` | hard one-off local questions | oMLX `:1234` after `ask-deep` / demand-load | live, on demand |
| `cloud-cheap` | bulk non-sensitive work, big context | a laptop's `ask-cloud` → Gemini directly, with that laptop's own key | live, client-only (ADR 0038) |
| `local-embed` | — | — | removed 2026-11-01, nothing called it (ADR 0018) |
| `local-code`, `local-chat` | — | alias names only; mean `main-brain` (D1) | collapsed |
| `cloud-code`, `cloud-frontier`, `cloud-frontier-direct`, `cloud-frontier-fast` | — | — | dormant, no keys |

## Enforcement

There is no gateway and no key scope (ADR 0016). The boundary is structural
in a different way:

| Path | Can it leave the host? | Why |
|---|---|---|
| Anything to `127.0.0.1:1234` | **no** | oMLX holds only local models |
| Zed on this host | **only if you pick a cloud provider** | Default is `hearth/main-brain`. A cloud provider or paid Zed Zeta sends text out. `zed-sync --check` allows that choice (ADR 0033, 0056). Tool egress: SearXNG in the `web` and `write-web` profiles. Write and Ask have `fetch` and `search_web` off |
| `ask`, `ask-*` on the host | **no** | point at `:1234` with the host token. There is no host `ask-cloud`: the host holds no cloud key (ADR 0038) |
| `ask-cloud` on a laptop | **yes** | the only command with a provider key, the laptop's own; it is explicit by name |
| Sandboxed agents | **no** | egress allowed to `127.0.0.1:1234` only |
| SearXNG, from Zed Web or Write + search | query: **yes** | the model stays on `:1234`. The query leaves from this machine's ISP address, with no browser cookie and no signed-in search account. See below |
| VS Code, Cline, OpenCode, Goose, Kilo | chat/agent model: **only if you pick a cloud provider**. Completions: **yes, to GitHub** (VS Code) | Default is `:1234`. A cloud provider in the client sends that prompt out (ADR 0056). Copilot inline completions and next edit suggestions send the text around the cursor to GitHub (ADR 0041). A repo can turn both off with `scripts/vscode-check.sh --show-sensitive`. Copilot code search stays off. A client's own web search may stay on. Keyword search is also this machine's SearXNG, including VS Code (ADR 0045, 0056) |

What is lost against the gateway: nothing refuses a cloud request you make
on purpose in a client. Choosing that provider on sensitive work is not
stopped. It is only made explicit. On the host, `ask` still cannot do it:
there is no cloud key for oMLX (ADR 0038).

**Never add a cloud model to oMLX**, and never give a remote backend an
`omlx` row in `config/roles.tsv`. That single rule is what makes `:1234`
safe for anything.

## Web search punctures the boundary

Zed, Cline, OpenCode, Goose, Kilo, and VS Code search through SearXNG on this machine
(`scripts/searxng.sh`, `scripts/searxng-mcp.mjs`, ADR 0022, 0029, 0045). The
model, the conversation and the files stay here. **The search query does not.**

SearXNG runs here and opens its own connections to Google, Bing and
DuckDuckGo, so those engines see this machine's ISP address. They do not
see a browser cookie or a signed-in account, and the query is not added to
one. That is the gain over a signed-in browser, over Cline's web search
(which posts the query to Cline), over OpenCode's `websearch` (Exa, Parallel,
Firecrawl, Tavily, or TinyFish) and over Zed's built-in `search_web`
(which posts it to Zed, then Exa). It is not anonymity. The search terms
still leave, from this house. A public SearXNG instance would hide the ISP
address and hand the query to whoever runs it, so the wrapper refuses any
URL except `http://127.0.0.1:8888`. The tunnel does not forward SearXNG
either: a laptop searches from the laptop. Open WebUI, the old chat page,
was removed (ADR 0044).

| Safe with web search on | Never with web search on |
|---|---|
| "How does framework X handle refresh tokens?" | "Search for <person name> <address>" |
| "What changed in the 2026 API spec?" | Anything quoting a name, address, or account figure |
| Framework and API questions | Anything you would not type into Google |

Search is on whenever Podman or Docker runs (ADR 0055).
`scripts/install-host.sh` turns `searxng_web_search` on in Kilo and VS Code
then, and the model decides when to call it. A client's own search also
stays on. An agent that can read files can put personal information from
those files into the next query, and that query leaves. For a thread that
holds names, addresses, or documents, stop Podman or Docker and re-run
`scripts/install-host.sh` (search goes off), or use a client or profile
that asks before each tool call.

Zed follows the same rule on two profiles (ADR 0022, 0029). **Web** sends
`searxng_web_search` to public engines, has no file tools, and stays on
`main-brain`. **Write + search** has Write's tools and no pinned model, so
a thread on `main-brain` or `deep-brain` can search and can read files into
the query. Each tool call asks first (`confirm`). Write and Ask do not
include SearXNG, or Zed's built-in `fetch` and `search_web`. Cline, OpenCode,
and Goose ask before the same tool when set up as `docs/IDES.md` says.
VS Code asks too (`chat.tools.global.autoApprove: false`). Kilo has not been
checked. Each client's own web search stays on (ADR 0055) and sends the
query to that vendor. `docs/MCP.md` uses the former legal-research profile as a
setup example; it is not installed.

## No fallbacks

There is no router, so nothing can quietly reroute a request to a cloud
model. If `main-brain` is not loaded, a request for it can be answered by
whatever model is loaded, under the name you asked for. That is a wrong
local answer, not a leak. `ask-deep` and the
laptop clients refuse to call `deep-brain` unless it is actually loaded, for
this reason. The earlier rule ("local roles never fall back to cloud")
existed because the inherited gateway had `local → gemini` fallbacks; see
`docs/HISTORY.md`.

## Break-glass

There is no second local server (ADR 0028).
If oMLX is wedged: `scripts/omlx.sh down`, then `scripts/omlx.sh up`.
Before changing anything, capture `~/Library/Logs/hearth-omlx.log`, the
footprint of the listener, and the concurrency bench at the failing settings.
