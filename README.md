<p align="center">
  <img src="assets/hearth-logo.svg" alt="Hearth: local inference. A man in a wingback chair works on a laptop by a fire, a black labrador asleep at his feet." width="360">
</p>

# Hearth

Hearth runs a coding model on a Mac you own. Your editor talks to it at `127.0.0.1:1234`. The model stays on that Mac.

Follow Quick start in order. The sections after it are reference. What was tried before is in [`docs/HISTORY.md`](docs/HISTORY.md).

## Quick start

This path is one Mac, local oMLX, and the default role for your RAM. Each script is safe to re-run. A script tells you what is left. A script never prints your token.

### 1. Download

Clone this repo. You need read access to it on GitHub. Open a terminal in the checkout.

```bash
git clone git@github.com:ouster/hearth.git ~/hearth
cd ~/hearth
```

---

### 2. oMLX

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/jundot/omlx/main/docs/images/icon-rounded-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/jundot/omlx/main/docs/images/icon-rounded-light.svg">
  <img alt="oMLX" height="28" src="https://raw.githubusercontent.com/jundot/omlx/main/docs/images/icon-rounded-light.svg">
</picture>

Download the DMG from the [oMLX releases](https://github.com/jundot/omlx/releases). Drag the app to Applications. Open it once. That creates `~/.omlx/`.

Other install paths are in [Install oMLX](#install-omlx).

---

### 3. Download the model for your RAM

Hearth has a `main-brain` sized for each Mac. Find your RAM, then download that row. Every model comes from [Hugging Face](https://huggingface.co). The exact repo and revision for each row are in the [**Live** table in `docs/MODELS.md`](docs/MODELS.md#live--omlx-adr-0026), and each one links to its download page. Step 4 has the command.

Not sure how much RAM you have? Apple menu → **About This Mac** → Memory.

| Your RAM | Download first | Size | How `main-brain` runs | Add later if you want |
|---|---|---|---|---|
| 64 GB or more | `main-brain` (64 GB row) | 22 GB | 3 requests at once, 256K context each | `coding-brain` (42 GB), `deep-brain` (40 GB) |
| 48 GB | `main-brain` (48 GB row) | 22 GB | 3 at once, 256K each | `deep-brain` (16 GB) |
| 32 GB | `main-brain`: default 17.8 GB, or alternative 20.4 GB | 17.8 or 20.4 GB | Default: 2 at once, 32K each. Alternative (stronger at code): 1 at a time, 32K | — |
| 24 GB | `main-brain`: default 8.2 GB, or alternative 7.5 GB | 8.2 or 7.5 GB | Default: 2 at once, 32K each. Alternative: 1 at a time, 32K | — |
| Under 24 GB | nothing | — | Use another Mac's brain over the tunnel ([Laptops](#laptops)) | — |

On 32 GB and 24 GB, `scripts/install-host.sh` asks which of the two you want, and offers to download it at the pinned revision. Change it later with `scripts/install-host.sh --main default` or `--main alt`.

Start with `main-brain` alone. It stays loaded, and every editor and `ask` call it. The others are swapped in when you ask for them, so you can download them later.

On 32 GB and 24 GB, set each editor's `main-brain` context to `32768` instead of the 256K shown under [Editors](#editors). A longer prompt is refused, not cut short.

The 64 GB row is benched on 64 GB hardware. The 48 GB row has run short turns on 48 GB. The 32 GB and 24 GB rows are sized from their weights and the models' cache needs, but have not yet run on a Mac that size (ADR 0057). On those Macs, `scripts/omlx.sh bench` after step 5 is that first bench. Commit its result under `bench/results/`.

Newer weights are under **Candidates by RAM** in the same file. Try one in the oMLX app if you want. It is not a Hearth role until a bench on your Mac says it wins.

You need Apple Silicon. Free disk space is the **Size** column above.

---

### 4. Hugging Face

<img alt="Hugging Face" height="28" src="https://cdn.simpleicons.org/huggingface" />

Install the Hugging Face CLI.

```bash
brew install huggingface-cli
```

In the Live table, copy the **Source** repo and the revision for your role.

```bash
hf download <source> --revision <revision> --local-dir ~/.hearth/models/<source>
```

The revision pins the files. If the short revision is refused, use the full commit hash from the model page.

---

### 5. Install the host and the loop guard

```bash
scripts/install-host.sh --check
scripts/install-host.sh
```

`install-host` starts oMLX with `main-brain`. It starts oMLX at login. It adds the `ask` commands to your shell. It prints one command you run yourself: `scripts/iogpu-wired.sh`. That command asks for your password so the GPU can use more memory.

It also starts the SearXNG container when Podman or Docker is installed (step 6), and installs the loop guard for Cline, VS Code, OpenCode, and Kilo. Restart those apps after it runs. `--check` reports and changes nothing. A laptop that does not run `install-host` runs `scripts/install-loop-guard.sh` on its own.

If the installer stops and asks for a host token, do the token step below. Then run `scripts/install-host.sh` again.

---

### 6. Search is optional

Podman and Docker are optional. Either one runs SearXNG on this Mac at `127.0.0.1:8888`. That is the local tool `searxng_web_search`. Skip both and the model still works.

OpenCode can use SearXNG. So can Cline, Kilo, Goose, Zed, and VS Code. The model calls whichever listed tool it wants. Podman or Docker is required only for the SearXNG column.

| Client | Own search | SearXNG on this Mac |
|---|---|---|
| Cline | Yes. The query goes to Cline | Yes. Add the server in [`docs/IDES.md`](docs/IDES.md). The installer turns that entry on or off |
| OpenCode | Yes. The query goes to the vendor | Yes. Add the server in [`docs/IDES.md`](docs/IDES.md). The installer turns that entry on or off |
| Kilo | Yes. The query can leave this Mac | Yes. `scripts/install-host.sh` writes the tool |
| Goose | No | Yes. Add the extension in [`docs/IDES.md`](docs/IDES.md). This is the search Hearth adds |
| Zed | Yes. The query goes to Zed | Yes, on the local search profile |
| VS Code | Copilot search goes to GitHub | Yes. `scripts/install-host.sh` writes the tool |

`scripts/install-host.sh` detects Podman and Docker. If neither is installed, it asks you to install Podman, Docker, or skip. If one is already installed, it does not ask. It then pulls the official image `docker.io/searxng/searxng`, pinned by digest in `scripts/searxng.sh`, and writes `settings.yml` in the container. There is no separate config file to install. If you skip, it turns `searxng_web_search` off. Own search stays. Login boot starts an engine that is already installed. The query still leaves. Do not search from a thread that holds names, addresses, or documents.

---

### 7. `main-brain`, `coding-brain`, `deep-brain`

| Role | Use it for | When it is loaded |
|---|---|---|
| `main-brain` | Everyday agent work. Three requests at once. 256K of context | Always, after boot |
| `coding-brain` | One coding session on a 64 GB Mac. 96K of context | You swap it in. It unloads `main-brain` |
| `deep-brain` | One hard question. Slower | You swap it in. It unloads the current agent. The previous agent comes back when you finish |

Editors call the role name. They do not load the weights. On the host, `scripts/demand-load.sh <role> up` loads a swap role. `down` restores `main-brain`.

---

### 8. Token. OpenSSL is optional

Local oMLX does not need TLS. You do not install OpenSSL for it. Traffic stays on `127.0.0.1`.

oMLX still checks a token on every request, including local ones. Store one or the installer cannot finish.

If the oMLX app already shows an API key, paste that key. Skip the command below.

Use the command only when you have no key yet. macOS already includes `openssl`. You do not install a package.

```bash
openssl rand -hex 32 | pbcopy
mkdir -p ~/.config/hearth && (umask 077 && printf 'OMLX_HOST_TOKEN=%s\n' "$(pbpaste)" >> ~/.config/hearth/env) && chmod 600 ~/.config/hearth/env && pbcopy </dev/null
```

Each editor can get its own token later. See [Editors](#editors).

---

### 9. Try it, then pick a client

Open a new terminal. Run `ask`. You are talking to `main-brain`.

For an editor, start with **Cline** or **Kilo**. Both can run the loop guard. Zed cannot.

<p>
<a href="#editors"><img alt="Cline" height="28" src="https://cdn.simpleicons.org/cline" /></a>
&nbsp; <a href="#editors">Cline</a>
&nbsp;&nbsp;
<a href="#editors"><img alt="Kilo" height="28" src="https://github.com/Kilo-Org.png?size=64" /></a>
&nbsp; <a href="#editors">Kilo</a>
&nbsp;&nbsp;
<a href="#editors"><img alt="VS Code" height="28" src="https://raw.githubusercontent.com/microsoft/vscode/main/resources/linux/code.png" /></a>
&nbsp; <a href="#editors">VS Code</a>
&nbsp;&nbsp;
<a href="#editors"><img alt="OpenCode" height="28" src="https://cdn.simpleicons.org/opencode" /></a>
&nbsp; <a href="#editors">OpenCode</a>
&nbsp;&nbsp;
<a href="#editors"><img alt="JetBrains" height="28" src="https://cdn.simpleicons.org/jetbrains" /></a>
&nbsp; <a href="#editors">JetBrains</a>
&nbsp;&nbsp;
<a href="#editors"><img alt="Zed" height="28" src="https://cdn.simpleicons.org/zedindustries" /></a>
&nbsp; <a href="#editors">Zed</a>
&nbsp;&nbsp;
<a href="#editors"><img alt="aider" height="28" src="https://github.com/Aider-AI.png?size=64" /></a>
&nbsp; <a href="#editors">aider</a>
</p>

Setup for each one is in [Editors](#editors).

## Appendix

Reference. The quick start above is the path for a new host. A laptop that only uses another Mac starts at [Laptops](#laptops).

## What you get

- **A coding model on hardware you own.** `main-brain` stays loaded
  on every host (256K × 3 on 48 GB and up, 32K on 24 and 32 GB) and serves agents in Cline, Kilo, VS Code,
  OpenCode, JetBrains IDEs, Zed and aider (ADR 0048). On a 64 GB host,
  `coding-brain` (96K × 1) can take its place for a session.
- **A bigger model when you need one (optional).** `ask-deep` loads
  `deep-brain`, a slower, more careful model. It swaps the current agent out
  for the session and restores it afterwards. Skip it and everything else
  still works.
- **Another host's brain (optional).** A laptop can use a more powerful
  Mac's brain over an SSH tunnel, with a key that can only open the tunnel
  and a token you can cancel on its own. A machine can run its own brain and
  use a bigger host too (ADR 0040).
- **The same names everywhere.** Editors and commands ask for a role such as
  `main-brain`, never a specific model, so upgrading a model changes no
  editor setting or command.
- **Edit prediction on a laptop.** `edit-brain` is a small model that
  suggests your next edit, on the laptop's own oMLX (ADR 0033).
- **Cloud only when you ask.** `ask-cloud` runs on a laptop with that
  laptop's own key. The host holds no cloud key, so nothing sent to `:1234`
  leaves your hardware (ADR 0038).
- **Agents that cannot loop forever.** A loop guard refuses the third
  identical tool call in a row and stops a run at its call budget (ADR 0036).
- **No silent fallback.** If a brain is down you get an error, never a quiet
  switch to the cloud.

## Words used here

| Word | Meaning |
|---|---|
| model, weights | The AI itself is a set of large files called weights, 16–45 GB each here, kept under `~/.hearth/models` |
| oMLX | The free Mac program that loads the weights and answers requests, in the same format as cloud AI services ([omlx.ai](https://omlx.ai)) |
| role, brain | A job name such as `main-brain`. Editors ask for the role; [`config/roles.tsv`](config/roles.tsv) says which model fills it. A *brain* is a role running on hardware you own |
| host | The Mac that runs oMLX and serves a brain |
| laptop, client | A machine that uses a host's brain over the network |
| `127.0.0.1:1234` | "This machine, port 1234": where oMLX answers. Nothing else on the network can reach it |
| tunnel | An SSH connection that makes the host's oMLX appear at `127.0.0.1` on the laptop, so it is never open on the network |
| token | A password every request must carry. Each laptop and editor gets its own, so you can cancel one without touching the others |
| RAM tier | Settings tested for one memory size. 8 GB is always held back for macOS and your apps |
| context, 96K / 256K | How much text a role reads at once. `main-brain` is 256K on 48 GB and up, 32K on 24 and 32 GB. `coding-brain` is 96K. `deep-brain` is 96K on 64 GB and 64K on 48 GB |
| slots | How many requests the model works on at the same time (`main-brain`: 3 on 48 GB and up; 2 for the default on 32 and 24 GB, 1 for the alternative; `coding-brain`: 1) |
| aider | A terminal coding assistant. `ask`, `coding-brain` and `ask-deep` start it |
| ADR | A short decision record in [`docs/decisions/`](docs/decisions/). "ADR 0040" is number 40 |

## Local brain or remote brain

A machine can serve its own brain, use another host's brain through the
tunnel, or both (ADR 0040).

| | **hearth** (this machine) | **hearth-remote** (another host) | **cloud-cheap** |
|---|---|---|---|
| Address | `127.0.0.1:1234` | `127.0.0.1:1235` on a dual machine; `:1234` on a plain laptop | Gemini |
| Commands | `ask`, `ask-deep`; `coding-brain` on 64 GB | `ask-remote`, `coding-brain-remote`, `ask-deep-remote` (no suffix on a plain laptop) | `ask-cloud` |
| Needs | 24 GB RAM or more (*Before you start*) | network, host awake | laptop's own key |
| Works offline | yes | no | no |
| Sensitive code | yes | yes: your hardware, your tunnel | **never** |
| Cost to this machine | about 34 GB on a short turn, 40 GB measured for a 200k prompt, plus battery and heat | almost none | none |
| Best when | travelling, no network, host asleep | on battery, long agent runs, RAM needed for other work | throwaway, non-sensitive questions |
| Fails when | not enough free RAM | tunnel down or host asleep (`ai-ping` says which) | no key or no network |

Both brains answer to the same role names. Each machine serves the model
benched for its RAM tier, so on a bigger host the same role can be a bigger
model.

## Before you start

- **A Mac with Apple Silicon** (M1 or later).
- **Memory.** Hearth holds back 8 GB for macOS and your apps, so a brain
  needs at least 24 GB of RAM:

  | RAM (usable) | Resident | Swap | State |
  |---|---|---|---|
  | 64 GB (56) | `main-brain` 256K × 3 | `coding-brain` 96K × 1; `deep-brain` 96K | **tested**: reference host (ADR 0048) |
  | 48 GB (40) | `main-brain` 256K × 3 | `deep-brain` 64K | **tested** on short turns; not yet benched on 48 GB hardware. No `coding-brain` (40 GB ceiling) |
  | 32 GB (24) | `main-brain` 32K × 2 (30B MoE, 3B active), or 32K × 1 (35B MoE, 3B active) | none | not yet run on 32 GB (ADR 0057) |
  | 24 GB (16) | `main-brain` 32K × 2 (dense 9B), or 32K × 1 (small MoE) | none | not yet run on 24 GB (ADR 0057) |
  | under 24 GB | none: use another host (*Laptops*) | — | — |

  The first 24 GB or 32 GB Mac to run `scripts/omlx.sh bench` benches that
  row. Which models these are, with measurements and download links:
  [`docs/MODELS.md`](docs/MODELS.md) → *Live* and *Tiers*.
- **Disk.** The **Size** column in Quick start step 3: 9 to 22 GB for
  `main-brain`, more for the optional roles.
- **Software.** [Homebrew](https://brew.sh), git, `jq`, oMLX, and the
  Hugging Face CLI for downloads (*Quick start* installs the last two).
  [Podman](https://podman.io) or Docker, both optional, for SearXNG. Quick start step 6. Without either, a client's own search still works. Goose and Zed's local search profile need SearXNG.

## Community benches

[Performance](https://omlx.ai/benchmarks) and [Intelligence](https://omlx.ai/benchmarks/intelligence) are runs people uploaded from the oMLX app (boards read 2026-11-09). Use them to see whether a model is even plausible on a Mac like yours. They do not make it a Hearth role. That still takes `bench/tasks` and `scripts/concurrency-bench.sh` on your machine, then a row in `config/roles.tsv` (rule 5). The names to try first are in [`docs/MODELS.md`](docs/MODELS.md) → *Candidates by RAM*.

Filter **Performance** to your chip and your RAM. A row is prefill tok/s, generation tok/s, and a context length on that machine. Open the run and read peak memory. It has to land under your ceiling, RAM minus 8. A fast row from a 128 GB or 256 GB Mac does not mean the model loads on a 24 GB or 32 GB Mac.

**Intelligence** is a different test on every row, often a short sample. The order is not a ranking. Treat a high score as "someone ran that test", then go back to Performance for speed and memory.

Run your own. The [DMG](https://github.com/jundot/omlx/releases) is the handy way to experiment: menu bar, model list, chat, and a bench you can share to those boards from the dashboard (oMLX 0.2.6 and later). The bench uses the app's prompts, not your files. A candidate that fits there is worth Hearth's bench. One that blows the ceiling is not.

### App server vs Hearth server

Hearth starts `omlx-server` with `scripts/omlx.sh up` (or login boot). The
Mac app starts its own server with **Start Server**. Both use
`127.0.0.1:1234` and share `~/.omlx/settings.json`. They are not the same
process. The app tracks the server *it* started. It does not treat a
Hearth-started process as Running (seen on oMLX 0.7.3, 2026-11-14).

While Hearth owns `:1234`:

- The app Server page often shows **Stopped** and Models stays empty.
- Security login can return **401** (wrong session key).
- Pasting into first-time setup returns **400**: `API key is already configured`.
- Do **not** press Start. That starts a second server on the same port.

Editors and the tunnel use the Hearth server. That path is
fine while the app looks empty.

### When the app should start the server

Use the app server for Downloads, the Models list, chat in the app, and
Throughput / Intelligence benches you will upload to omlx.ai.

```bash
scripts/omlx.sh down          # nothing on 127.0.0.1:1234
# oMLX.app → Start Server → Models / benches
# oMLX.app → Stop
scripts/omlx.sh up            # Hearth takes :1234 again
```

`scripts/omlx.sh status` must show nothing on `:1234` before Start. A fresh
app can bind port 8000 until Hearth merges settings. Stop the app server
before `up`.

### When it should not

Once `scripts/omlx.sh up` or login boot (`com.hearth.boot`) is serving
`127.0.0.1:1234`, leave the app closed or open only as a viewer. Do not
Start. `up` sets `auto_start_on_launch: false` so opening the app does not
bind the port again.

`scripts/omlx.sh down` stops a Hearth-started server. It does not stop one
you started from the app. Stop that one in the app, then run `up`. If the
app is already serving `:1234`, `up` attaches and does not replace the
process.

Keep the bind on loopback. Do not turn on Serve on Local Network. A
client-only laptop has no local `hearth` and does not start a server.

## Install oMLX

Quick start step 2 covers the usual way. These are all three, in detail.
Hearth and oMLX share `~/.omlx/settings.json`. `scripts/omlx.sh up` **merges**
host policy into that file (loopback, CORS off, `auto_start_on_launch: false`,
RAM envelope, host token) and does **not** wipe app UI / aliases / MCP prefs.
If oMLX is already listening on `:1234`, `up` configures that process in place
and does not take it over.

Project: [omlx.ai](https://omlx.ai) · source: [github.com/jundot/omlx](https://github.com/jundot/omlx) ·
DMG: [Releases](https://github.com/jundot/omlx/releases).

### A — oMLX app first, then Hearth

1. Install the [oMLX DMG](https://github.com/jundot/omlx/releases) → Applications.
   Open the app once so it creates `~/.omlx/` and `~/.omlx/bin/omlx`.
2. Copy this repo, put role weights in `~/.hearth/models/…`, store the oMLX
   API key as `OMLX_HOST_TOKEN` in `~/.config/hearth/env` (mode 600).
3. `scripts/omlx.sh up` — attaches if the app is already serving `:1234`,
   otherwise starts the CLI under Hearth’s launchd agent. Sets
   `auto_start_on_launch: false` so the app does not fight for the port later.
4. For day-to-day serving, use Hearth on `:1234`. For app Models / benches,
   hand the port to the app (see *App server vs Hearth server* above).
   Ops: [`docs/RUNBOOK.md`](docs/RUNBOOK.md).

### B — Hearth first, then the oMLX app

1. Install a headless CLI (Homebrew formula below, or a venv under
   `~/.omlx/venv`), clone this repo, weights + `OMLX_HOST_TOKEN` as above.
2. `scripts/omlx.sh up` — starts oMLX on `127.0.0.1:1234` via launchd.
3. Later, install the [DMG](https://github.com/jundot/omlx/releases) if you want
   the menu-bar UI. Next `up` prefers `~/.omlx/bin/omlx` (app CLI), merges
   settings, and leaves an already-running server alone aside from policy.

### C — Headless only (no Mac app)

Native kernels need full Xcode, then the Metal toolchain. Current Xcode does
not ship that component in the base install. Homebrew’s `python@3.11` bottle
also needs Command Line Tools at `/Library/Developer/CommandLineTools`.

```bash
xcode-select --install
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
xcodebuild -runFirstLaunch
xcodebuild -downloadComponent MetalToolchain

brew tap jundot/omlx https://github.com/jundot/omlx
brew trust --formula jundot/omlx/omlx
brew install jundot/omlx/omlx --with-custom-kernel
```

Then use Hearth’s agent, not `omlx start` alone:

```bash
scripts/omlx.sh up
```

`brew trust` is required before the formula installs. Metal download is also
Xcode → Settings → Components → Metal Toolchain. After `xcode-select --install`,
switch back to Xcode.app so `metal` is visible. Confirm with
`xcrun -sdk macosx metal --version`.

## Usage

### On the host

```bash
# Brains (ADR 0039)
ask                # aider with openai/main-brain (resident)
main-brain         # same as ask (ask-main also still works)
coding-brain       # 64 GB only: swap coding-brain in, aider, restore main-brain (ADR 0048)
ask-arch           # aider architect mode (resident on both sides)
ask-deep           # aider on deep-brain: slow, careful, loaded for the session only (ADR 0020)
deep-brain         # same as ask-deep
# No cloud alias on the host: ask-cloud is laptop-only (ADR 0038)

# Server management
ai-load            # scripts/omlx.sh up — start oMLX and load main-brain
ai-loaded          # scripts/omlx.sh status
ai-restart         # stop and start oMLX on 127.0.0.1:1234
ai-log             # tail ~/Library/Logs/hearth-omlx.log
ai-status          # scripts/status.sh
ai-health          # scripts/healthcheck.sh
ai-boot            # scripts/boot.sh
```

### On a laptop

Source `~/.hearth-client.sh` (set by `client/install-client.sh`). On macOS,
`ai-tunnel` once to accept the host fingerprint, then `ai-tunnel-install`:
launchd restarts the forwards when they drop and at login. Linux stays on
`ai-tunnel`. Everything below goes through the tunnel to the host's oMLX.
On a machine that is both (ADR 0040), the same commands end in `-remote`
(`ask-remote`, `ask-deep-remote`) and the tunnel is on `:1235`.

```bash
# Tunnel management
ai-tunnel-install  # macOS: LaunchAgent keeps the tunnel up
ai-tunnel          # open it now (kickstarts the agent if installed)
ai-tunnel-stop     # unload the agent and close the tunnel
ai-ping            # check tunnel + server health (up / DOWN / BAD TOKEN)
ai-models          # list models available through the tunnel

# Asking
ai-ask "question"  # one-shot question without aider
ask                # aider with main-brain (also: main-brain)
ask-arch           # aider architect mode, resident on both sides
coding-brain       # aider on the host's coding-brain (64 GB host only)
ask-deep           # aider on the host's deep-brain (also: deep-brain)
                   # Both need the role loaded on the host first:
                   # scripts/demand-load.sh <role> up, there (ADR 0052)
ask-cloud          # Gemini via THIS machine's own key — the only cloud alias

```

aider and `ask-*` are in [`docs/IDES.md`](docs/IDES.md).

## Editors

Start with **Cline** or **Kilo**. Both can run the loop guard. Zed cannot. VS Code and OpenCode can. They take more settings. JetBrains AI Assistant has no hook. Use Cline inside a JetBrains IDE when you want the guard there. aider is the terminal path (`ask`).

<p>
<a href="#cline-desktop-vs-code-jetbrains-cli--trial-adr-0036"><img alt="Cline" height="48" src="https://cdn.simpleicons.org/cline" /></a>
&nbsp; <a href="#cline-desktop-vs-code-jetbrains-cli--trial-adr-0036">Cline</a>
&nbsp;&nbsp;
<a href="#kilo"><img alt="Kilo" height="48" src="https://github.com/Kilo-Org.png?size=128" /></a>
&nbsp; <a href="#kilo">Kilo</a>
&nbsp;&nbsp;
<a href="#vs-code-1122-trial-adr-0036"><img alt="VS Code" height="48" src="https://raw.githubusercontent.com/microsoft/vscode/main/resources/linux/code.png" /></a>
&nbsp; <a href="#vs-code-1122-trial-adr-0036">VS Code</a>
&nbsp;&nbsp;
<a href="#opencode-trial-adr-0043"><img alt="OpenCode" height="48" src="https://cdn.simpleicons.org/opencode" /></a>
&nbsp; <a href="#opencode-trial-adr-0043">OpenCode</a>
&nbsp;&nbsp;
<a href="#jetbrains-ides-ai-assistant"><img alt="JetBrains" height="48" src="https://cdn.simpleicons.org/jetbrains" /></a>
&nbsp; <a href="#jetbrains-ides-ai-assistant">JetBrains</a>
&nbsp;&nbsp;
<a href="#zed"><img alt="Zed" height="48" src="https://cdn.simpleicons.org/zedindustries" /></a>
&nbsp; <a href="#zed">Zed</a>
&nbsp;&nbsp;
<a href="#usage"><img alt="aider" height="48" src="https://github.com/Aider-AI.png?size=128" /></a>
&nbsp; <a href="#usage">aider</a>
</p>

Every editor defaults to the role `main-brain` at `http://127.0.0.1:1234/v1` (ADR 0048). On the host that address is local. On a laptop it is the tunnel. `coding-brain` (64 GB host) and `deep-brain` are swap roles. Pick one only after `scripts/demand-load.sh <role> up` on the host. Switch back to `main-brain` after `down`. Authenticate with a token. Use your laptop token, or a per-editor token you can revoke on its own (`scripts/omlx.sh sub-key add <editor>-<machine>` on the host). Names are letters, digits, `-` and `_`. An editor may also have a cloud provider. That call leaves the machine. oMLX at `:1234` stays local (ADR 0056). On a dual machine (ADR 0040), add a second provider, `hearth-remote`, at `http://127.0.0.1:1235/v1`. Full detail is in [`docs/IDES.md`](docs/IDES.md).

**Loops.** `scripts/loop-guard.sh` runs before every tool call in VS Code, Cline, OpenCode, and Kilo (ADR 0036, 0043). It refuses the third identical call in a row. It stops the run after 80 calls in one session. Run `scripts/install-loop-guard.sh` once per machine to cover every repo. This repo is wired already (`.github/hooks/`, `.clinerules/hooks/`, `.opencode/plugins/`, `.kilo/plugin/`). Refusals are logged to `~/Library/Logs/hearth-loop-guard.log`. Zed has no hooks. See below.

**Check any client in a few steps** (hearth folder open):

1. Point the base URL at `http://127.0.0.1:1299/v1`, a port where nothing
   answers, and send a prompt. It must fail with an error, which proves the
   editor has no hidden cloud fallback. Then set it back.
2. "Create `scratch-smoke.sh` containing `if [[ $x < 1 ]]; then echo hi; fi`,
   read it back, then delete it." Keeps the `<`.
3. "Read `AGENTS.md` three times in a row with the read tool. Don't change
   anything." The third call is refused, and a line appears in the log.

### <img alt="" height="16" src="https://raw.githubusercontent.com/microsoft/vscode/main/resources/linux/code.png" /> VS Code (1.122+, trial, ADR 0036)

Two files in `~/Library/Application Support/Code/User/`. Check both with
`scripts/vscode-check.sh` (exit 0 = clean). `--show` prints the settings.

Chat and the agent default to `main-brain`. Inline completions and next
edit suggestions are Microsoft's: they need a GitHub sign-in, and the
text around the cursor goes to GitHub's servers (ADR 0041). A sensitive
repo turns both off in its own `.vscode/settings.json`
(`scripts/vscode-check.sh --show-sensitive`). A cloud model in VS Code is
your choice. `scripts/vscode-check.sh` warns and does not fail.

`scripts/install-host.sh` writes `searxng_web_search` when Podman or Docker
is running. It writes
`~/Library/Application Support/Code/User/mcp.json` for the Local harness
and `~/.copilot/mcp-config.json` for the Copilot harness. It removes that
entry when neither runtime is running. Restart VS Code. Copilot's own
search still goes to GitHub. The model can call either tool.

Copilot Free, Student, and Pro all send those completions to GitHub. Allowances below are from
GitHub's billing docs and plans page, and from the GitHub Education
post of 1 June 2026, read 2026-11-09. One AI credit is $0.01 of model
use. Completions and next edit suggestions are not billed as credits
on paid plans. Chat, the Copilot agent, and the Copilot CLI are.

| Plan | Inline suggestions | Credits for chat and agent |
|---|---|---|
| Free | 2,000 a month | an allowance GitHub does not publish; auto model selection only; no extra credits for sale |
| Student (verified) | unlimited | 200 a month; auto model selection only |
| Pro ($10 a month) | unlimited | 1,000 base plus a 500 flex allotment, 1,500 today; GitHub says the flex part can change |

A request is not one credit. A round that sends about 30,000 tokens and
receives 1,000 back costs about 0.7 credits on MAI-Code-1.1-Flash, about
3.5 on Claude Haiku 4.5, and about 17.5 on Claude Opus 5, before cache
writes (GitHub's model price table, 2026-11-09). An agent task is many
rounds and the prompt grows, so eight rounds at the Haiku size are on
the order of 30 credits, and more once the transcript lengthens. That
is a handful of tasks on the student allowance and a few dozen on Pro.
`main-brain` spends none of those credits, so the long sessions belong
on Hearth. Ghost text on the Free plan still stops at 2,000 for the month.

`settings.json` (JSONC, so comments are allowed). Completions are on;
code search stays off, and agent requests are capped:

```jsonc
"github.copilot.enable": { "*": true },                // ghost text, via Microsoft
"github.copilot.nextEditSuggestions.enabled": true,   // next edit, via Microsoft
"github.copilot.chat.codesearch.enabled": false,      // GitHub embeddings stay off
"telemetry.telemetryLevel": "off",
"chat.agent.maxRequests": 40,                          // pauses and asks to continue
"chat.tools.global.autoApprove": false,
"chat.mcp.discovery.enabled": {                        // object form in 1.144
    "claude-desktop": false, "windsurf": false,
    "cursor-global": false, "cursor-workspace": false
},
"chat.useHooks": true,                                 // runs the loop guard
"chat.useAgentsMdFile": true,
"chat.planAgent.defaultModel": "main-brain (customendpoint)"
```

`chatLanguageModels.json` holds the model. Give it no provider-level
`url`: that would list every role oMLX reports.

```jsonc
[
  {
    "name": "hearth",
    "vendor": "customendpoint",
    "apiKey": "${input:…}",          // written by VS Code, see below
    "apiType": "chat-completions",
    "models": [
      {
        "id": "main-brain",
        "name": "main-brain",
        "url": "http://127.0.0.1:1234/v1",
        "toolCalling": true,
        "vision": false,
        "thinking": true,
        "streaming": true,
        "maxInputTokens": 245760,
        "maxOutputTokens": 16384
      },
      {
        "id": "coding-brain",
        "name": "coding-brain",
        "url": "http://127.0.0.1:1234/v1",
        "toolCalling": true,
        "vision": false,
        "thinking": true,
        "streaming": true,
        "maxInputTokens": 81920,
        "maxOutputTokens": 16384
      }
    ]
  }
]
```

Leave `apiKey` out when writing the file. Then set the key in **Chat:
Manage Language Models** → `hearth`. VS Code keeps it in its secret store
and writes the `${input:…}` reference itself. A placeholder typed by hand
has no secret behind it, so requests fail with "API key required" (1.144).
Never paste the key itself into the file. `vscode-check.sh` fails if a
literal key sits in a file other users can read. Then, in Chat, pick
`main-brain` and the **Local** session target. List `coding-brain` on a
64 GB host only, and demand-load before picking it.

### <img alt="" height="16" src="https://cdn.simpleicons.org/cline" /> Cline (Desktop, VS Code, JetBrains, CLI — trial, ADR 0036)

Cline's first screens push **Sign in** / Cline Pass. Skip them. Hearth is
BYOK OpenAI Compatible only — Sign in, Cline Pass, and Usage-Billing send
the prompt to Cline's cloud.

**0. Past Sign in (Desktop first run)**

1. **Get started**
2. Skip the purple **Sign in** / **Sign up** card (marked Recommended)
3. Open **Use your own API key** (key icon, under the Sign-in card)
4. **Choose a provider** → **OpenAI Compatible** (scroll; not OpenAI)
5. Fill the table below → **Connect**

Already past onboarding? Settings → Provider → BYOK → Add Provider →
OpenAI Compatible. Same fields.

**1. Provider fields**

| Field | Value |
|---|---|
| Provider ID | `hearth` |
| Base URL | `http://127.0.0.1:1234/v1` |
| Model Source URL | leave empty (do not fetch a remote model list) |
| API key | paste your hearth token (host key or `cline-<machine>` sub-key) |
| Capabilities | streaming, tools, reasoning |
| Prompt cache | off (oMLX already caches; no client flag) |

**Models** — add all three roles by hand (empty Model Source URL). Default
selection: `main-brain`.

| Model id | Context | When to pick it |
|---|---|---|
| `main-brain` | `262144` | Default. Resident on every host; always up after boot |
| `coding-brain` | `98304` | 64 GB host only. After `scripts/demand-load.sh coding-brain up` on the host |
| `deep-brain` | `65536` | After `scripts/demand-load.sh deep-brain up` on the host. 65536 fits every tier; a 64 GB host serves 98304 (ADR 0053) |

Cline only **selects** a role. It does not load or unload weights. On the
host, `demand-load.sh <role> up` / `down` (or `coding-brain` / `ask-deep`)
swaps RAM. A laptop cannot load a host's roles (ADR 0052).
`coding-brain` and `deep-brain` each evict `main-brain` for the session
(ADR 0048). Pick a swap role in Cline only while it is loaded; after `down`,
switch the model picker back to `main-brain`. There is no cloud fallback,
but a call to a role that is not loaded can be answered by the role that
is, without saying so.

**2. Privacy** — Settings → General: turn off usage and error reporting.
Connectors / Composio: off. If a Slack (or other) auth link appears, do
not authorise it. Sign out of a Cline account if there is no switch;
Hearth needs only the key above.

**3. Hooks** — Feature settings → Enable Hooks, then run
`scripts/install-loop-guard.sh` once (verified 2026-11-08 in Desktop and
PyCharm).

Cline reads `AGENTS.md` and `.clinerules/`. Detail and SearXNG notes:
`docs/IDES.md`.

### <img alt="" height="16" src="https://github.com/Kilo-Org.png?size=64" /> Kilo

Use the same OpenAI Compatible fields as Cline. Provider id `hearth`. Base URL `http://127.0.0.1:1234/v1`. Model `main-brain`. Leave the model list fetch empty and add the roles by hand.

Skip Kilo sign-in and the Kilo Gateway. A Gateway login can send a later call off this Mac. Log out of it, or pin the main model, the small model, and the subagent model to `main-brain`.

On the host, `scripts/omlx.sh sub-key add kilo-<machine>`. On a laptop, start `ai-tunnel` first. Run `scripts/install-loop-guard.sh` once if you have not already. `scripts/install-host.sh` lists `searxng_web_search` in `~/.config/kilo/kilo.json` when Podman or Docker is running, and turns it off when neither is. Kilo's own search stays. The model can call either tool. Restart Kilo. It loads `~/.config/kilo/plugin/hearth-loop-guard.js`. This repo also has `.kilo/plugin/hearth-loop-guard.js`. `KILO_PURE=1` skips that plugin.

A live Kilo session has not been checked on this host. The three checks under **Check any client** still apply.

### <img alt="" height="16" src="https://cdn.simpleicons.org/opencode" /> OpenCode (trial, ADR 0043)

Agent harness (CLI / TUI / desktop) on `main-brain`. Install from
[opencode.ai](https://opencode.ai), then on the host
`scripts/omlx.sh sub-key add opencode-<machine>`. On a laptop, `ai-tunnel`
must be up first.

`~/.config/opencode/opencode.json` (mode 600 if it holds the key). Provider
id `hearth`, default `main-brain`. Shape matches what oMLX's OpenCode
writer uses today:

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "model": "hearth/main-brain",
  "websearch": false,
  "provider": {
    "hearth": {
      "npm": "@ai-sdk/openai-compatible",
      "name": "hearth",
      "options": {
        "baseURL": "http://127.0.0.1:1234/v1",
        "apiKey": "opencode-<machine> token"
      },
      "models": {
        "main-brain": {
          "name": "main-brain",
          "limit": { "context": 262144, "output": 16384 }
        },
        "coding-brain": {
          "name": "coding-brain",
          "limit": { "context": 98304, "output": 16384 }
        },
        "deep-brain": {
          "name": "deep-brain",
          "limit": { "context": 65536, "output": 16384 }  // 98304 on a 64 GB host (ADR 0053)
        }
      }
    }
  }
}
```

Type the sub-key yourself; never commit it. Add the SearXNG MCP server and the `webfetch` deny from `docs/IDES.md` (ADR 0045). Do not set `SEARXNG_URL`. A cloud or OpenRouter provider may stay. That call leaves the machine (ADR 0056). Dual machine (ADR 0040): add
`hearth-remote` the same way at `http://127.0.0.1:1235/v1`.

Run `scripts/install-loop-guard.sh` once, then restart OpenCode so it loads
`~/.config/opencode/plugins/hearth-loop-guard/`. This repo already has
`.opencode/plugins/hearth-loop-guard/`. OpenCode reads `AGENTS.md`.

T3 Code can drive OpenCode from a phone later; it does not support local
models today, so that path is deferred (`docs/MOBILE.md`).

### <img alt="" height="16" src="https://cdn.simpleicons.org/jetbrains" /> JetBrains IDEs (AI Assistant)

1. Settings → Tools → AI Assistant → Providers & API keys → **OpenAI
   Compatible**. Base URL `http://127.0.0.1:1234/v1`, your key (kept in
   the IDE's password store). **Test Connection**.
2. **Assign `main-brain` by hand** to chat and every feature you use. A
   feature with no local model assigned can fall back to JetBrains' cloud
   if a subscription is signed in. Demand-load before picking a swap role.
3. **Offline mode** is the privacy option for a repo. A JetBrains cloud
   model is your choice. That call leaves the machine.

AI Assistant has no hooks.

### <img alt="" height="16" src="https://cdn.simpleicons.org/cline" /> Cline in JetBrains

Cline is the option when you want the loop guard inside a JetBrains IDE.
Install Marketplace plugin 28247, then View → Tool Windows → Cline. The
provider is the same `hearth` BYOK setup as Cline above: base URL
`http://127.0.0.1:1234/v1`, model `main-brain`, Model Source URL empty.
Run `scripts/install-loop-guard.sh` once. On 2026-11-08 the global hook
stopped the third identical read in PyCharm. Cline's servers and Cline
Pass are the same choice as elsewhere: available, and not private.

### <img alt="" height="16" src="https://cdn.simpleicons.org/zedindustries" /> Zed

`~/.config/zed/settings.json`, provider `hearth` (OpenAI-compatible) →
`main-brain` in every default model slot. `scripts/zed-sync.sh` writes
labels with context × slots from `roles.tsv`. Tool calls ask first
(`agent.tool_permissions.default: "confirm"`). Threads on `main-brain`
compact at 170,000 tokens; a `coding-brain` thread needs about 80,000.

**Zed loops, and Hearth cannot stop it there.** Zed has no tool hooks and
no per-turn request cap, so the loop guard does not cover it. Two shapes
show up with local models: the same tool call repeated, and the same
reasoning passage repeated. The ADR 0024 loop, where the old server
silently trimmed long prompts, is gone, because oMLX refuses instead. What
helps today:

- Keep `confirm`: a loop cannot run unattended, it just becomes tedious to
  click through. Setting read tools to `allow` lets a read loop run unasked.
- An incomplete directory name makes the agent retry `cd`. Set `ask_user`
  to `true` in the `write` and `write-web` profiles, and set
  `agent.tool_permissions.tools.terminal.default` to `confirm`. In
  `~/.config/zed/AGENTS.md`, tell the agent: if a path does not resolve,
  call `find_path` or `list_directory` once, then ask. Do not repeat a
  command that just failed.
- Run Cline as an ACP agent inside Zed for the guard. Hooks under ACP are
  not yet tested.
- Upstream: [zed-industries/zed#66686](https://github.com/zed-industries/zed/pull/66686)
  stops a turn on the third repeated tool call or reasoning passage. A
  per-turn request cap is proposed in
  [discussion #66689](https://github.com/zed-industries/zed/discussions/66689).

Zed MCP tools are `context_servers`, started as a stdio child where Zed
runs. A networked server goes only in an agent profile named for where
its traffic goes, never in Write. See [`docs/MCP.md`](docs/MCP.md).

## Laptops

SSH tunnel only — the server never listens on the LAN. Each laptop gets its
own host token and an SSH key that can forward to `:1234` and
nothing else. SearXNG stays on the laptop (ADR 0045). The token name is `laptop-` plus a short name, for example
`laptop-m5-air`:

```bash
scripts/omlx.sh sub-key add laptop-m5-air    # new: host user types the token
scripts/client-setup.sh m5-air               # prints both paths
```

`m5-air` and `laptop-m5-air` are the same machine. When `laptop-m5-air` is
already in `scripts/omlx.sh sub-key list`, skip add. The laptop uses the
token already in `~/.hearth-key`. The list prints names only, so a lost token
is replaced with revoke, then add. Details in [`docs/LAPTOP.md`](docs/LAPTOP.md).
Never port-forward `:22`, `:1234` or `:8888`.

A laptop may also run its own oMLX for `edit-brain` (edit prediction with
the tunnel down, ADR 0033; `client/edit-model.sh laptop-up`). Lock it the
same way as the host's: bound to `127.0.0.1`, an API key required, and
**CORS off**. oMLX's own default allows every origin (`"cors_origins":
["*"]`), which lets any web page you visit try requests against it. In
`~/.omlx/settings.json` set `"server": {"cors_origins": []}`, then:

```bash
brew services restart omlx
```

Check that a cross-site preflight gets no `access-control-allow-origin`
header back:

```bash
curl -s -o /dev/null -D - -X OPTIONS http://127.0.0.1:8000/v1/models -H 'Origin: https://example.com' -H 'Access-Control-Request-Method: GET' | grep -i access-control-allow-origin
```

No output means CORS is off. The host's `scripts/omlx.sh up` writes
`cors_origins: []` itself, and preflight fails if it is on.

## One machine, both roles

A laptop with the RAM for a benched tier can run its own brain and still
reach a bigger host (ADR 0040). Its own oMLX is always `127.0.0.1:1234`, the
port the sandbox, scripts and editors use. The tunnel moves aside:

| | This machine | The bigger host, through the tunnel |
|---|---|---|
| oMLX | `127.0.0.1:1234` | `127.0.0.1:1235` |
| SearXNG | `:8888` on this machine | its own `:8888`. The tunnel does not forward it |
| Shell | `ask`, `ask-deep`; `coding-brain` on 64 GB | `ask-remote`, `coding-brain-remote`, `ask-deep-remote` |
| Editor provider | `hearth` | `hearth-remote` |

Both are your own hardware, so both are brains (rule 3). To convert a laptop:

1. `client/install-client.sh --dual`
2. in a new shell, `ai-tunnel-stop && ai-tunnel-install`, which moves the
   tunnel to 1235
3. `brew services stop omlx`, if a brew-run oMLX serves `edit-brain` on 8000
4. `scripts/install-host.sh`. It serves the `main-brain` row for this machine's RAM (24 GB and up). Under 24 GB it prints a suggestion and stops
5. `client/edit-model.sh laptop-up`, to serve `edit-brain` from the new oMLX

## How it works

### Roles, not model names

Model names change every few months. Writing one into shell commands,
editor settings and laptop configs makes every upgrade a hunt. Hearth uses
**roles** instead: `main-brain`, `coding-brain`, `deep-brain` and `edit-brain` run on your
own hardware, and `cloud-cheap` is the laptop-only cloud role. Concrete
models appear in exactly two files, [`config/roles.tsv`](config/roles.tsv)
and [`docs/MODELS.md`](docs/MODELS.md). oMLX advertises each model under its
role name (ADR 0034).

```mermaid
flowchart LR
    subgraph host["Host"]
        editors["Editors<br/>VS Code, Cline, JetBrains, Zed"]
        aider["aider: ask, ask-deep"]
        sbx["sandboxed agents<br/>can reach 127.0.0.1:1234 only"]
        srv["oMLX 127.0.0.1:1234<br/>main-brain resident<br/>coding-brain / deep-brain on demand<br/>token required"]
    end
    subgraph laptop["Laptop"]
        lapps["Editors and aider"]
        own["own oMLX, optional<br/>edit-brain, or a brain on a dual machine"]
    end
    cloud["Gemini<br/>laptop's own key"]
    searx["SearXNG<br/>opt-in search"]

    editors --> srv
    aider --> srv
    sbx --> srv
    lapps -->|"SSH tunnel: :1234, or :1235 on a dual machine"| srv
    lapps --> own
    lapps -.->|"ask-cloud only"| cloud
    editors -.->|"Zed Web and Write + search"| searx

    classDef localCls fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef leaveCls fill:#FAEEDA,stroke:#854F0B,color:#633806
    class srv,own localCls
    class cloud,searx leaveCls
```

### Three guarantees

1. **Privacy is structural.** oMLX holds only local models, so anything
   sent to `:1234` stays on the machine by construction. The host holds no
   cloud key at all; only a laptop's `ask-cloud` has one (ADR 0038).
   Sandboxed agents can reach `127.0.0.1:1234` and nothing else
   (`scripts/sandbox-probe.sh`).
2. **No silent route changes.** There is no router, so there is no fallback
   to leak through. If the resident role is down, requests fail.
3. **Nothing is claimed without being measured.** Role and serving changes
   get an ADR and a bench (`bench/results/`, committed).

## Using an AI assistant with this repo

Claude Code reads `CLAUDE.md`; Cursor reads `AGENTS.md` (a symlink to it) and
`CLAUDE.md`. Both pick the rules up from the repo root with no setup. The top
of `CLAUDE.md` tells the assistant which machine it is on, because the host and
a laptop get very different instructions.

**Portable user rules** (every project, not only Hearth): run
`scripts/install-global-rules.sh`. It installs `rules/global-rules.md` and
`rules/user-bootstrap.md` into Claude, Cursor (`~/.cursor/rules/hearth-*.mdc`),
Cline, OpenCode and Zed. Marker blocks and those `hearth-*` filenames update
in place; text outside markers and Cursor Settings → User Rules are left
alone. Legacy `ai-stack` markers migrate to `hearth`. Check without writing:
`scripts/install-global-rules.sh --check`. VS Code Chat, JetBrains AI
Assistant, aider and Xcode use the repo `AGENTS.md` / `CLAUDE.md` inside this
checkout instead.

Skills live in `.claude/skills/`. Claude Code, VS Code (Agent Skills) and
Cline all load them from there. Ask in plain words, for example "set up this
laptop for hearth", and the matching one loads:

| Skill | For |
|---|---|
| `hearth-host-setup` | first-time host setup or repair: oMLX, weights, token, autostart, preflight, registering a laptop or editor key |
| `hearth-laptop-setup` | a laptop's tunnel, client script and token, then proving `ai-ping` and that the key is tunnel-only |
| `hearth-editor-setup` | VS Code, Cline, JetBrains or Zed on `main-brain`, plus the three checks (no fallback, tool loop, loop guard) |
| `hearth-implement` | plan-approved changes (ADR when needed, minimal diff, named checks) |
| `hearth-review` | critique only; second slot on `main-brain` when fan-out fits (ADR 0050) |

Setup skills first check which machine they are on, and stop on the wrong one.
None of them reads a key or token file. The docs stay the source of truth;
the skills only give the order, the stops and the checks. Always-on principles
are in `rules/user-bootstrap.md` (Karpathy four; ADR 0050).

### Setting up a laptop

On the laptop, clone the repo (it needs read access to the GitHub remote),
open it in Claude Code or Cursor, and paste:

> I'm on a laptop, setting it up to use the hearth host. Read the "Which
> machine are you on?" block in CLAUDE.md, then follow docs/LAPTOP.md →
> AI-assisted setup step by step. Never read, print or copy my key or token
> files, and never ask me to paste a secret into this chat — tell me the
> command and I'll run it myself. Stop whenever a step has to happen on the
> host.

The assistant does the plumbing (SSH key, `~/.ssh/config`, client script,
shell rc) and the checks; you type the secrets and do the two host-side steps.
Cursor can help with setup but **cannot use hearth as a model provider** — its
servers make the model calls, so they would need the host exposed publicly.
Use Cline or Kilo for `main-brain` on the laptop (*Editors* above). VS Code, OpenCode, a JetBrains IDE, Zed, and aider also work. Cline and Kilo are the ones with the loop guard and the shortest setup.

### Changing this repo

Run it on the host, and start with:

> Read CLAUDE.md, and docs/ROUTING.md if this touches routing. Plan first and
> wait for my approval before changing anything. Before saying it's done, run
> scripts/preflight.sh (and scripts/healthcheck.sh if you touched the server)
> and show me the result: exit 0 pass, 1 real problem, 2 could not run.

The rules it must keep are in `CLAUDE.md`. The ones most often broken: model
names only in `config/roles.tsv` and `docs/MODELS.md`; nothing against the
removed gateway (`:4000`, `:11434`, LiteLLM); never read
`~/.config/hearth/env`; bash 3.2; Mermaid only.

## Security notes

- SearXNG search is on whenever Podman or Docker runs, and the model
  decides when to call it (ADR 0055). The **search query leaves** even when
  the model stays local. A thread that holds names, addresses, or documents
  needs search off. See `docs/ROUTING.md`.
- `docs/MCP.md` includes a worked example of confining networked tools to a
  named Zed profile; the example server is not installed.
- Prompt-injection / agent containment: `docs/THREAT-MODEL.md`, ADR 0007.
- Every oMLX, host or laptop, binds `127.0.0.1`, requires a key, and has
  CORS off (see *Laptops*).

## Layout

```
CLAUDE.md / AGENTS.md   rules for coding agents in this repo
config/roles.tsv        role → model key, context, slots
docs/                   architecture, routing, models, runbook, history, ADRs
scripts/                omlx, benches, sandbox, client setup, …
client/                 laptop shims (bash/zsh + PowerShell), SSH-tunnel based
bench/tasks/            fixed prompts for comparing models
bench/results/          every bench run, committed
```

## Examples

Project showcase from this repo. Each links to a live repository:

- **[recipe-app](https://github.com/ouster/recipe-app)** — Full-stack recipe app built with Next.js 16, Tailwind CSS, shadcn/ui, and Supabase. 8 curated recipes across 6 cuisines, search/filter, favorites, and a database schema with RLS policies. See [Appendix](#appendix) for the model and client that generated it.

## Appendix

### HW / Model / Client used for example projects

| Project | Hardware | Model | Agent Client | Date |
|---|---|---|---|---|
| [recipe-app](https://github.com/ouster/recipe-app) | MacBook Pro, M5 Pro, 48 GB | `main-brain` — Qwen3.6-35B-A3B OptiQ 4-bit (v3.5 MoE, ~3B active) | Cline | 2026-11-29 · ~20 min · ~160k tok context |

**recipe-app** was scaffolded and iteratively built in a single Cline session on this 48 GB MacBook Pro M5 running Hearth's `main-brain` role via oMLX on `127.0.0.1:1234`. The model is [Qwen3.6-35B-A3B OptiQ 4-bit](https://huggingface.co/mlx-community/Qwen3.6-35B-A3B-OptiQ-4bit) — a Mixture-of-Experts architecture with ~35B total parameters but only ~3B active per token, with a vision tower embedded in the weights. No cloud model was used; all inference ran on local Apple Silicon hardware.

## License

MIT — see [LICENSE](LICENSE).
