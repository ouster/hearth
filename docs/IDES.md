# Editors: Zed and aider (VS Code, Cline and OpenCode on trial)

Two primary tools, deliberately. They are good at different halves of the work
and both address roles rather than model names, so neither needs touching when
a model changes. VS Code, Cline and OpenCode are on trial beside them.

| | aider | Zed |
|---|---|---|
| Where | terminal | editor |
| Unit of work | a diff you approve | inline edits and agent runs |
| Best for | changes you want to review before they land | exploring, refactoring in place |
| Agent | n/a — it always shows you the diff | yes, with restrictable tools |

---

## aider

### Config

```yaml
# ~/.aider.conf.yml
# Roles, not model names. OPENAI_API_BASE + OPENAI_API_KEY come from
# scripts/aliases.zsh per invocation. Default resident is main-brain (ADR 0048).
model: openai/main-brain
weak-model: openai/main-brain
dark-mode: true
auto-commits: true
map-tokens: 4096
```

`weak-model` is used for commit messages and summaries. Point it at the same
resident role as `model`. A laptop's `ask-cloud` overrides both with the
Gemini id from `config/roles.tsv`. The host has no `ask-cloud` (ADR 0038).

### Architect mode

aider can split planning from editing. Both sides use the resident role; the
value left is that the design step stays visible.

```bash
ask-arch       # aider --architect on the resident role (main-brain)
coding-brain   # 64 GB host: swap coding-brain in, aider, restore main-brain
```

`ask-deep` runs aider on `deep-brain`, loaded in place of the current agent
(ADR 0020, 0028, 0047). Swap roles are also in Zed's model picker, labelled
"load first": a request to an unloaded role can be answered by whatever is
loaded, without saying so. Run `scripts/demand-load.sh <role> up` on the host
before picking
`coding-brain` or `deep-brain` in an editor, and switch back to `main-brain`
after `down` (ADR 0048).

### Switching mid-session

```
/model openai/main-brain      default resident
/model openai/coding-brain    64 GB host, only after demand-load coding-brain up
                              (cloud: quit, and run `ask-cloud` on a laptop —
                               the host holds no cloud key, ADR 0038)
/ask                          question without editing anything
/architect                    toggle architect mode
```

`/ask` is worth the habit — it answers without proposing a diff, which keeps you
deciding what to change.

### Deliberate review

You have `auto-commits: true`, which is convenient and also the setting most
likely to let a change land without you reading it. For anything touching
flagged sensitive code:

```bash
aider --no-auto-commits
```

---

## Zed

### Point it at oMLX

Directly in `~/.config/zed/settings.json` (ADR 0016). Every model slot —
agent, inline assistant, commit message, thread summary, compaction,
subagent — defaults to `hearth/main-brain` (ADR 0048). List `deep-brain`
too, and `coding-brain` on a 64 GB host; their `display_name` says to
demand-load first.
A cloud provider in Zed is your choice (ADR 0056). The default stays `hearth/main-brain`. `ask-cloud` remains a laptop command (ADR 0038).

```json
{
  "agent": {
    "default_model":          { "provider": "hearth", "model": "main-brain" },
    "inline_assistant_model": { "provider": "hearth", "model": "main-brain" },
    "commit_message_model":   { "provider": "hearth", "model": "main-brain" },
    "thread_summary_model":   { "provider": "hearth", "model": "main-brain" },
    "compaction_model":       { "provider": "hearth", "model": "main-brain" },
    "subagent_model":         { "provider": "hearth", "model": "main-brain" },
    "auto_compact":           { "enabled": true, "threshold": 170000 }
  },
  "language_models": {
    "openai_compatible": {
      "hearth": {
        "api_url": "http://127.0.0.1:1234/v1",
        "available_models": [
          { "name": "main-brain", "display_name": "<written by scripts/zed-sync.sh>", "max_tokens": 262144 },
          { "name": "coding-brain", "display_name": "<written by scripts/zed-sync.sh>", "max_tokens": 98304 },
          { "name": "deep-brain", "display_name": "<written by scripts/zed-sync.sh>", "max_tokens": 65536 }
        ]
      }
    }
  }
}
```

Automatic compaction for `main-brain` runs at 170,000 tokens (262,144
window). Zed has one threshold, so lower it to about 80,000 for a session on
`coding-brain` (96K window), or compact by hand.
Past that the server refuses the prompt, and Zed compacts on that error.
170,000 leaves the old ~21,000-token count lag plus Zed's 65,536 output
budget inside the trained window. A 90% threshold (about 236,000) would
let a long think run past 262,144. Compaction summarizes the older turns, sends
that summary plus the recent turns, and leaves the original thread in the
panel under **Context Compacted**. `/compact` does the same by hand.
**New From Summary** starts a fresh thread from it. The summary replaces the
cached prefix, so the next turn reads the new thread from the start.

`name` is the role and is what Zed sends. `display_name` and `max_tokens`
are generated by `scripts/zed-sync.sh` from `config/roles.tsv`: the label is
`role — <weights-leaf> — ctx × slots` so the picker shows the backing model
and its window while the request still uses the role (ADR 0034, 0047), and
`max_tokens` matches the role's context. Preflight warns if they drift. Add
a new role's entry by hand once; the sync keeps it current.

The sync writes only inside the local `hearth` provider. On a dual machine
(ADR 0040) `hearth-remote` is read and never written: this repo does not
know the other host's RAM tier, so label those entries by hand with the role
only, e.g. `main-brain (remote)`. An entry there that carries this machine's
label is reported as drift. A demand role you do not list under `hearth` is
a note, not drift. Zed's `hearth` belongs on `http://127.0.0.1:1234/v1`.

The token goes in through the UI (Agent panel → settings → `hearth` → API
key) so it lands in the keychain rather than a dotfile. Use the host token on
this machine; each laptop gets its own (phase 4).

### MCP example: auslaw

`auslaw` is not installed. `docs/MCP.md` uses its former setup as a worked
example: a reviewed stdio child, no jade cookie, seven AustLII tools exposed
only in a Research profile, and confirmation before each call.

Zed's built-in **Write** profile sets `enable_all_context_servers: true`
(Zed 1.26 defaults), which would expose any configured server in an ordinary
thread. Settings must redefine Write with that set to `false`. A profile
override **replaces** the built-in profile (`name` is required, tools are not
merged), so the override must carry the full intended tool list. Re-check
Write and Ask after a Zed upgrade: a partial override can fail the whole
settings load. `tool_permissions.default` is `confirm`, so each MCP call asks
first.

If auslaw is restored, switching to Research is the act of saying "this query
goes to AustLII." Follow the prerequisites, UI fields, JSON profile and checks
in `docs/MCP.md`; do not infer a command from this document.

Write and Ask set `fetch` and `search_web` to false. Zed's built-in Ask
profile includes both, so Ask is overridden here the same way Write is.
Search is the Web profile, or Write + search when the thread also edits.

### MCP: searxng

`searxng` is a `context_servers` stdio entry. The command is
`/opt/homebrew/bin/node` and the argument is this repo's
`scripts/searxng-mcp.mjs` (`docs/MCP.md`, ADR 0022, 0029, 0045). The wrapper
sends the query through SearXNG on this machine (`127.0.0.1:8888`) and
ignores a `SEARXNG_URL` in the entry. Only `searxng_web_search` is advertised.
Each tool call asks first.

**Web** has an empty built-in tool map and `default_model` `hearth/main-brain`.
A search result cannot read a file.

**Write + search** (`write-web`) has Write's tools and no pinned model, so
the thread stays on `main-brain` or `deep-brain`. It can read files and put
them into the query. It is not the default profile.

Switching to either profile is the act of saying "this query goes to the
search engines". Write + search can read a file and put personal information
from it into that query.

### On a laptop

Through an SSH tunnel to the host — `docs/LAPTOP.md`. Zed points at
`http://127.0.0.1:1234/v1` exactly as on the host (the tunnel's local end),
with the **laptop's own** token (`laptop-m5-air` in `~/.hearth-key`). On macOS,
`ai-tunnel-install` keeps the tunnel up; otherwise run `ai-tunnel` before
opening Zed. A Gemini
provider is allowed on the laptop (D3). Web stays on `hearth/main-brain`.
Write + search has no pinned model. Do not switch either profile to Gemini.

Zed's SSH remote projects also work: edit files on the host over SSH while
the model call goes through the tunnel. That needs a normal SSH key, not the
tunnel-only one.

### Thinking

Thinking for `main-brain` is set on the server by `scripts/omlx.sh`
(`docs/MODELS.md`), and healthcheck fails without it. Leave
`enable_thinking` out of `agent.default_model`. In Zed 1.27 an
`openai_compatible` model supports thinking only if its `available_models`
entry sets `reasoning_effort`; without that, `enable_thinking` is forced off
and no reasoning field is sent, so the server default applies (read from
`crates/language_models/src/provider/open_ai_compatible.rs` at v1.27.0).
Adding `reasoning_effort` would change that: `enable_thinking: false` would
then send effort `none`. Do not add it.

### Edit prediction

Three choices. Default is off. Host oMLX does not serve edit prediction
(ADR 0033 amend: the 2026-11-07 paired gate failed).

**1. Off (default).** Safe for every buffer. Zed 1.27 key:

```json
{ "edit_predictions": { "provider": "none" } }
```

On the Free plan, `"provider": "zed"` still posts to Zed and gets 403 — the
request has already left (this laptop's Zed log, 2026-10-31). Keep `none`
until you pick an option below.

**2. Laptop `edit-brain` (local).** Build weights
(`docs/MODELS.md` → *Building `edit-brain`*), then
`client/edit-model.sh laptop-up` and `client/edit-model.sh bench`. Point Zed
at the laptop's own oMLX (port 8000 by default):

```json
"edit_predictions": {
  "provider": "open_ai_compatible_api",
  "open_ai_compatible_api": {
    "api_url": "http://127.0.0.1:8000/v1/completions",
    "model": "edit-brain",
    "prompt_format": "sweep",
    "max_output_tokens": 512
  }
}
```

The key goes in through the UI (status bar edit-prediction menu → Configure
Providers → OpenAI-compatible API key), so it lands in the keychain — use the
laptop oMLX's own key. Works with the tunnel down. Do not point this at the
host through the tunnel: host `:1234` does not load `edit-brain`, and when it
did, agent c3 starved predictions.

**3. Paid Zed Zeta (cloud).** With a paid Zed plan, `"provider": "zed"` uses
Zed's hosted Zeta. Cursor context leaves the machine. Allowed only for
buffers that `docs/ROUTING.md` would send to cloud — never for sensitive,
PII, credentials, or flagged repos (rule 3). `scripts/zed-sync.sh --check`
(and preflight) still report DRIFT for `"zed"` on purpose: enabling it is
an operator override, not a green path. Do not add Zeta (or any other cloud
model) as a host Zed language-model provider.

`client/edit-model.sh` is the one script a laptop runs for option 2: it
writes only `~/.hearth/models` and the laptop's own oMLX.

### Sandbox (Zed 1.14)

Since Zed 1.14 (August 2026) the agent panel's **terminal and fetch tools**
run sandboxed by default: no writes outside the project or to `.git`, no
network. It does **not** cover the edit tool, MCP servers (so not
`searxng`), ACP agents, the normal terminal, or LSP servers. It complements
`tool_permissions`; it does not replace `scripts/sandboxed.sh` for aider.

`agent.sandbox_permissions.network_hosts` widens it. Every host listed
there is an egress path for an injected agent (`docs/THREAT-MODEL.md`,
accepted risk 1). Keep it empty on the host; on a laptop, list only what a
thread needs and say why.

### External agents (ACP)

Zed can run other vendors' agents (Claude Code, Codex, Gemini CLI and others)
over the Agent Client Protocol, installed from the ACP Registry. None of the
controls above apply to them: profiles and `tool_permissions` govern only
Zed's own agent, the sandbox does not cover them, and they call their own
cloud with their own keys. Zed may also forward its MCP servers to them.

**No ACP agent on the host.** On a laptop one is a cloud tool like
`ask-cloud`: non-sensitive repos only.

### Agent profiles — the reason Zed is here

Zed's agent has **profiles with configurable tool access**. You can define one
that reads and proposes but cannot apply edits or run commands, and a separate
one that can.

That is the closest thing shipping today to an assistant that helps without
taking over, and it is why Zed earns its place here. JetBrains now runs its
agent on local models too (see *Other editors*), but Zed's profiles are the
finer-grained control.

Suggested split:

- **explore** — read files, search, discuss. No edits, no terminal. Use when you
  are trying to understand something.
- **build** — full tools. Use when you already know what you want.

The distinction is not about safety. It is about which mode you are in.

---

## JetBrains AI Assistant

Optional. Calls `main-brain` the same way Zed does. On a laptop the tunnel
must be up (`ai-tunnel`).

1. **Host:** a key for this IDE, so it can be revoked on its own:
   `scripts/omlx.sh sub-key add jetbrains-<laptop>` (prompt does not echo).
2. **IDE:** Settings → Tools → AI Assistant → Providers & API keys →
   **OpenAI Compatible**. Base URL `http://127.0.0.1:1234/v1`. Type the key
   into the API key field; the IDE keeps it in its own password store.
   **Test Connection**.
3. **Assign the model by hand.** Models from an OpenAI-compatible endpoint
   are not assigned to features automatically. Pick `main-brain` for chat
   and each feature you use. Demand-load before `coding-brain` or `deep-brain`.
4. **Offline mode** is the privacy option for a repo. A cloud provider or a
   JetBrains AI subscription model is your choice (ADR 0056). A feature with
   no local model assigned may use JetBrains' cloud if a subscription is
   signed in.

Not verified against oMLX: whether Test Connection passes oMLX's token check,
and whether Junie uses a local provider from the IDE or only from Junie CLI.
One JetBrains IDE configures all of them only if settings sync is on; each
IDE otherwise needs steps 2–4.

## Xcode 27

Optional. Swift work only.

1. **Host:** `scripts/omlx.sh sub-key add xcode-<laptop>`.
2. **Xcode:** Settings → Intelligence → Add a Chat Provider → **Internet
   Hosted**. URL `http://127.0.0.1:1234` (no `/v1`: Xcode adds the path).
   Header `Authorization`; type the key, without `Bearer` (Xcode adds it).
   Model `main-brain` (default). Also list `deep-brain`, and `coding-brain` on a 64 GB host; demand-load before picking them.
3. **No Claude, Gemini or OpenAI agent** in Intelligence for sensitive repos,
   and none on the host. ACP agents added to Xcode follow
   *External agents (ACP)* above.

"Locally Hosted" does not work here: it takes only a port and sends no key,
and oMLX refuses a request without one. Not verified: whether Internet
Hosted accepts plain `http`. If it refuses, say so in this file rather than
adding a TLS proxy in front of `:1234`.

---

## VS Code, Cline and OpenCode (trial, ADR 0036, 0043)

On trial beside Zed for agent work, with a loop guard Zed cannot have.
Each defaults to `main-brain` at `127.0.0.1:1234` with its own sub-key: on
the host directly, on a laptop through `ai-tunnel`. A cloud provider in the
client is your choice (ADR 0056). `:1234` stays local. VS Code and Cline setup follows vendor docs read
2026-11-08; OpenCode follows oMLX's OpenCode writer and OpenCode's plugin
docs, read 2026-11-09. Client gates against oMLX are still open for
OpenCode.

### Loop guard

`scripts/loop-guard.sh` runs before every tool call. It denies the same
call (tool + arguments) made 3 times in a row, and stops the run after 80
calls in one session. The state resets after 30 idle minutes. Tune it
with `HEARTH_LOOP_REPEAT`, `HEARTH_LOOP_BUDGET` and `HEARTH_LOOP_IDLE_MIN`
in the editor's environment. It fails open, so treat it as a brake and
not a control (ADR 0007). Denials go to
`~/Library/Logs/hearth-loop-guard.log`, which records the tool name and a
hash only, never the arguments.

| Where | How it is wired |
|---|---|
| This repo, VS Code | `.github/hooks/hearth-loop-guard.json` |
| This repo, Cline | `.clinerules/hooks/PreToolUse` |
| This repo, OpenCode | `.opencode/plugins/hearth-loop-guard/` (throws on deny) |
| This repo, Kilo | `.kilo/plugin/hearth-loop-guard.js` (throws on deny) |
| Every other repo | `scripts/install-loop-guard.sh` writes the Cline hook, the VS Code Copilot hook, `~/.config/opencode/plugins/hearth-loop-guard/index.js`, and `~/.config/kilo/plugin/hearth-loop-guard.js`. `--check`, `--remove` |

If VS Code's Local harness ignores `~/.copilot/hooks`, add that folder to
`chat.hookFilesLocations`. Restart OpenCode and Kilo after installing the plugin.
`KILO_PURE=1` skips Kilo's plugin. Kilo loads every `.js` file in `.kilo/plugin/` and `~/.config/kilo/plugin/`. The plugin throws from `tool.execute.before` (Kilo plugin docs, read 2026-11-29). A live Kilo session has not been checked.
`preflight.sh` runs `loop-guard.sh --self-test`.

**Check it in each client:** ask the agent to read the same file three
times without changing anything. The third call should be refused, or in
Cline the task should stop, and a line should appear in the log.

### VS Code

1. **VS Code 1.122 or later.** Hooks need 1.109, and BYOK without a GitHub
   login needs 1.122. Use Code → Check for Updates, or
   `brew upgrade --cask visual-studio-code`.
2. **On the host:** `scripts/omlx.sh sub-key add vscode-<machine>`. On a laptop,
   `ai-tunnel` must be up first.
3. **Settings:** `scripts/vscode-check.sh --show` prints the block to merge
   into user settings. It turns Copilot inline completions (ghost text) and
   next edit suggestions **on** — they go to GitHub, allowed by ADR 0041.
   Copilot Free is 2,000 inline suggestions a month. Copilot Student is
   unlimited completions and 200 AI credits a month (GitHub Education,
   1 June 2026). Copilot Pro is $10 a month, unlimited completions, and
   1,500 credits today (1,000 base plus 500 flex). Chat and Copilot's
   agent spend those credits; a 30,000-token round is about 3.5 credits
   on Claude Haiku 4.5 and about 17.5 on Claude Opus 5, so a student
   month is a handful of agent tasks (GitHub price table, read
   2026-11-09). The README has the table. `main-brain` spends none of
   the credits. It keeps Copilot code search off, turns off telemetry, and caps
   `chat.agent.maxRequests` at 40. **Sensitive repos opt out:** paste
   `scripts/vscode-check.sh --show-sensitive` into that repo's
   `.vscode/settings.json` (workspace settings win), then
   `scripts/vscode-check.sh --workspace <repo>` must exit 0. Open sensitive
   work in its own window: Copilot also reads other open tabs.
4. **Model:** Chat: Manage Language Models → Add Models → Custom Endpoint →
   Chat Completions. URL `http://127.0.0.1:1234/v1`, model id
   `main-brain`, tool calling on, max input tokens 245760 (262144 minus
   output budget; see `roles.tsv`). On a 64 GB host, optionally add
   `coding-brain` at max input 81920 (98304 minus the 16384 output budget) for after demand-load. Set the key in Manage Language Models → `hearth`.
   VS Code keeps it in its secret store and writes a `${input:…}` reference
   into `chatLanguageModels.json`. A hand-typed placeholder has no secret
   behind it ("API key required", 1.144). The README has both files'
   full format.
5. **Utility models:** set `chat.utilityModel` and `chat.utilitySmallModel`
   to the same `main-brain` entry. Their default is GitHub Copilot, which
   sends titles and commit messages to GitHub if you are signed in.
6. **Harness:** use the Local session target. The Copilot harness needs the
   experimental `chat.agentHost.byokModels.enabled` setting for your own
   model.
7. `scripts/vscode-check.sh` should then exit 0.

VS Code reads `AGENTS.md` (`chat.useAgentsMdFile`), so the repo rules
apply.

8. **Web search.** Copilot's own search goes to GitHub. Local search is
   `searxng_web_search` (ADR 0045, 0055, 0056). `scripts/install-host.sh`
   writes it when Podman or Docker is running, and removes it when neither
   is. Two files, checked against the VS Code MCP docs on 2026-11-29.
   The Local harness reads `servers` in
   `~/Library/Application Support/Code/User/mcp.json`. The Copilot harness
   reads `mcpServers` in `~/.copilot/mcp-config.json`. Same command. Do not
   set `SEARXNG_URL`. Restart VS Code.

```json
{
  "servers": {
    "searxng": {
      "type": "stdio",
      "command": "/opt/homebrew/bin/node",
      "args": ["/path/to/hearth/scripts/searxng-mcp.mjs"],
      "tools": ["searxng_web_search"]
    }
  }
}
```

### Cline (VS Code, JetBrains, Desktop, CLI)

README → *Cline* has the field table. Extra detail here:

1. **On the host:** `scripts/omlx.sh sub-key add cline-<machine>`. On a laptop,
   `ai-tunnel` must be up first.
2. **Past Sign in, then provider:** Desktop first run pushes Sign in —
   skip it. Path: Get started → **Use your own API key** (not Sign in) →
   OpenAI Compatible → fill README → *Cline* (field + models tables).
   Later: Settings → Provider → BYOK → Add Provider. ID `hearth`, Base URL
   `http://127.0.0.1:1234/v1`, Model Source URL empty. Add models
   `main-brain` (262144), `deep-brain` (65536 fits every tier; 98304 on a 64 GB host), and on a 64 GB host
   `coding-brain` (98304); default `main-brain`.
   `hearth-remote` on a dual machine is the tunnel,
   `http://127.0.0.1:1235/v1`.
   Cline selects a role; it does not demand-load —
   run `scripts/demand-load.sh <role> up` on the host before picking a
   swap role, then `down` and switch Cline back. Capabilities: streaming,
   tools, reasoning; prompt cache off. Sign in, Cline Pass, and
   Usage-Billing send work to Cline. Leave them off when you want that
   work to stay here.
3. **Settings → General:** clear "Allow error and usage reporting". It is
   on by default. The docs say it excludes code and prompts, but it still
   sends usage data.
4. **Web search.** Cline's own search may stay on. It sends the query to
   Cline. Local search is a second tool, `searxng_web_search`, from
   `scripts/searxng-mcp.mjs` (ADR 0045, 0055). In
   `~/.cline/data/globalState.json`, `autoApprovalSettings.actions.useBrowser`
   and `useMcp` stay false, so the browser and each MCP call ask first.
   `~/.cline/data/settings/cline_mcp_settings.json` starts
   `scripts/searxng-mcp.mjs` with `autoApprove` empty (ADR 0045). Cline
   cannot hide one tool of a server; the wrapper is what keeps
   `web_url_read` off.
5. **Feature settings → Enable Hooks.** Turn on **Use Compact Prompt** for
   local models.
6. Cline reads `AGENTS.md` and `.clinerules/`.
7. **Composio connectors off.** A signed-in account can get
   `COMPOSIO_BETA` (Slack and other services via Composio's cloud). On
   2026-11-08 a session offered a Slack auth link unprompted — egress with
   no cloud model. Do not authorise. Sign out if there is no switch;
   Hearth needs only the key.

JetBrains: Marketplace plugin 28247, View → Tool Windows → Cline. On
2026-11-08 the global hook (`~/Documents/Cline/Hooks/PreToolUse`)
stopped the third identical read in both PyCharm and Cline Desktop.
Run `scripts/install-loop-guard.sh` once per machine.
CLI (`npm install -g cline`): set `"telemetryOptOut": true` and
`"tools": {"web_search": {"enabled": false}}` in
`~/.cline/data/settings/global-settings.json`. CLI hooks are off in
`--yolo` mode.

**Not verified:** whether either client passes oMLX's token check, the
exact hook stdin field names on the installed versions, and VS Code's
`chatLanguageModels.json` file name and location.

### OpenCode (trial, ADR 0043)

1. **Install** the OpenCode CLI from [opencode.ai](https://opencode.ai)
   (`curl -fsSL https://opencode.ai/install | bash`, or their current
   docs). Confirm `opencode --version`.
2. **On the host:** `scripts/omlx.sh sub-key add opencode-<machine>`. On a
   laptop, `ai-tunnel` must be up first.
3. **Config:** `~/.config/opencode/opencode.json`, mode 600 if it holds the
   key. Provider id `hearth`, model `hearth/main-brain`, base URL
   `http://127.0.0.1:1234/v1`. Default `main-brain`; list `coding-brain`
   (64 GB host) and `deep-brain` too and demand-load before using them.
   The README has the full JSON. Type the sub-key into `options.apiKey`
   yourself (or whatever secret path your OpenCode build documents) — never
   commit it. Dual machine: add `hearth-remote` at
   `http://127.0.0.1:1235/v1` the same way (ADR 0040).
4. A cloud provider may stay (ADR 0056). That call leaves the machine.
   Turn telemetry off when the setting exists.
5. **Loop guard:** `scripts/install-loop-guard.sh` once, then restart
   OpenCode. This repo's `.opencode/plugins/hearth-loop-guard/` covers
   work inside the hearth checkout. The plugin shells out to
   `loop-guard.sh --format opencode` and throws on deny.
6. OpenCode reads `AGENTS.md` (project and `~/.config/opencode/AGENTS.md`).
7. **Web search.** OpenCode's own search may stay on. It sends the query
   to the vendor. Local search is `searxng_web_search` (ADR 0045, 0055).
   Add the server and these permissions. Checked
   against the OpenCode docs on 2026-11-10: servers live under
   `mcp.servers`. `codemode: false` puts the tool on the native list.
   `webfetch` is a separate permission from search.

```jsonc
{
  "mcp": {
    "servers": {
      "searxng": {
        "type": "local",
        "command": ["/opt/homebrew/bin/node", "/path/to/hearth/scripts/searxng-mcp.mjs"],
        "codemode": false
      }
    }
  },
  "permissions": [
    { "action": "webfetch", "resource": "*", "effect": "deny" },
    { "action": "searxng_*", "resource": "*", "effect": "ask" }
  ]
}
```

Do not set a `SEARXNG_URL`. The wrapper forces `http://127.0.0.1:8888`.
A project config replaces a global server of the same name, so a project
that repeats `searxng` has to repeat this command.

**Not verified on this host:** tool calling and streaming against oMLX,
token check, the installed OpenCode plugin load shape (1.x vs 2.x), and
whether a dead base URL fails without a cloud fallback. Run the three
editor checks in the README before treating the trial as passed.

T3 Code is deferred: it can orchestrate OpenCode from a phone, but its
FAQ rejects local models (read 2026-11-09). See `docs/MOBILE.md`.

### Kilo

Kilo's own search stays on. The model can call that tool or
`searxng_web_search`. `scripts/install-host.sh` sets the local tool on
only when Podman or Docker is running. It sets `enabled` to false when
neither is. Restart Kilo after that. A `kilo.jsonc` file is not
rewritten. Paste this block yourself. Do not set `SEARXNG_URL`.
Checked against the Kilo MCP docs on 2026-11-29.

```json
{
  "mcp": {
    "searxng": {
      "type": "local",
      "command": ["/opt/homebrew/bin/node", "/path/to/hearth/scripts/searxng-mcp.mjs"],
      "enabled": true
    }
  }
}
```

### Goose

Goose has no vendor web search. Its tools are extensions.
`~/.config/goose/config.yaml` (checked against the Goose config docs on
2026-11-10):

```yaml
extensions:
  searxng:
    type: stdio
    name: searxng
    enabled: true
    cmd: /opt/homebrew/bin/node
    args:
      - /path/to/hearth/scripts/searxng-mcp.mjs
    envs: {}
    timeout: 300
    available_tools:
      - searxng_web_search
```

`available_tools` is a second allow-list. The wrapper is the one that holds
if that field is emptied. Leave Goose's other extensions as they were; this
block only adds search. Goose was not installed on the machine that wrote
this.

## Why two tools, and why this matters

The 2026 research on AI-assisted development is not comfortable reading.
Developers using AI assistance scored **17% lower on comprehension** afterwards,
with the steepest decline among those who fully delegated (Shen and Tamkin,
2026). The framing that stuck is **output up, capability down** — and the
distinction between *atrophy*, losing skills you had, and *foreclosure*, never
building them. Roughly half of programmer actions in LLM-assisted workflows show
identifiable cognitive bias, mostly anchoring on whatever the model proposed
first (Zhou et al., 2026).

Nothing ships to address this. The one paper directly on it —
[Agents That Teach](https://arxiv.org/html/2607.06101) — is a design proposal,
not a product. The measurement is years ahead of the tooling.

So the mitigations here are choices, not features:

- **aider shows a diff and waits.** That is friction, and the friction is the
  point. `/ask` and `--no-auto-commits` add more when you want it.
- **Zed's explore profile can't edit.** Reading and discussing without the option
  to apply keeps you deciding.
- **Local models are weaker, and that is quietly protective.** A model that
  cannot one-shot the answer keeps you in the loop — the opposite of how model
  quality is usually discussed.
- **Architect mode separates deciding from typing**, which keeps the design
  decision visible instead of buried in a diff.

None of this is about distrusting the output. It is about noticing when you have
stopped thinking, which by definition is not something you notice.

---

## Other editors

Not recommended here, recorded so the question does not come round again.
Checked 2026-11-07 by web search; vendor claims, not tested on this host.
Rule 3 applies to all of them: a tool that sends code to a cloud service,
for indexing or an agent, leaves the machine. Use it when you mean to.

| Editor | Local models | Cloud by default | State |
|---|---|---|---|
| JetBrains (AI Assistant, Junie) — setup above | Ollama, LM Studio, LiteLLM. Local models can be assigned to features beyond chat. Junie (out of beta June 2026, on ACP) can use them; one JetBrains answer says only from Junie CLI. "Junie Local" bundles its own local model and needs a 64 GB M5 Mac | JetBrains AI subscription or own keys | Most credible second editor for local work. Not benched against oMLX's token auth |
| Xcode 27 — setup above | "Locally Hosted" provider by port (Intelligence settings). Unverified whether it can send oMLX's token | Built-in Claude, Gemini and OpenAI agents with your own keys; ACP agents | Swift only. Locally Hosted at `:1234` is the local path. Its cloud agents are your choice (ADR 0056) |
| VS Code + Copilot | Custom Endpoint, no GitHub login from 1.122 (Local harness) for chat. Inline completions and NES go to GitHub, allowed outside sensitive repos (needs a GitHub sign-in and Copilot plan, ADR 0041); code search stays off | Copilot | On trial — setup above (ADR 0036) |
| Cursor | Custom endpoint possible; earlier it rejected non-HTTPS base URLs | Indexing and search use Cursor's cloud | Not used here |
| Windsurf, Kiro, Antigravity | Nothing found | Agent-first cloud IDEs | Not used here |
| Cline | OpenAI Compatible provider; VS Code, JetBrains, CLI | No (telemetry on by default) | On trial — setup above (ADR 0036) |
| OpenCode | OpenAI-compatible provider in `opencode.json`; CLI / TUI / desktop | Bring-your-own; cloud providers exist — keep them off the host for sensitive work | On trial — setup above (ADR 0043). T3 remote control deferred |
| aider | Any OpenAI-compatible endpoint | No | The second tool |
