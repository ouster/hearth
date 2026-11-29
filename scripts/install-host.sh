#!/bin/bash
# Set up this machine as a Hearth host: its own brain on 127.0.0.1:1234
# (ADR 0040). Runs the existing steps in order and stops at the first one
# that needs you. Safe to re-run.
#
#   scripts/install-host.sh --check    # report, change nothing
#   scripts/install-host.sh            # do what can be done, report the rest
#   scripts/install-host.sh --main default|alt
#                                      # 24 GB: which main-brain (ADR 0057)
#
# Never reads a token. You type secrets in your own terminal; this script
# only checks file modes. Steps that need sudo (scripts/iogpu-wired.sh) are
# printed, not run.
#
# On a machine that is also a client of another host, run
# client/install-client.sh --dual first: the tunnel must leave 1234.
#
# Exit 0 all ok, 1 something needs you, 2 could not run.

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "${ROOT}/scripts/lib.sh"

CHECK=0
MAIN_PICK=""
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --main) MAIN_PICK="${2:-}"; shift ;;
    -h|--help) sed -n '2,18p' "$0"; exit 0 ;;
    *) echo "usage: $0 [--check] [--main default|alt]"; exit 2 ;;
  esac
  shift
done
case "$MAIN_PICK" in ""|default|alt) ;; *) echo "usage: --main default|alt"; exit 2 ;; esac

rc=0
ok()   { printf 'ok      %s\n' "$1"; }
todo() { printf 'TODO    %s\n' "$1"; rc=1; }
stop() { printf 'STOP    %s\n' "$1"; exit 1; }
mode_ok() { [ -f "$1" ] && [ "$(ls -l "$1" | cut -c5-10)" = "------" ] && [ -s "$1" ]; }
# Name match only: the token's value is never read here.
has_env_name() { [ -f "$HEARTH_ENV" ] && grep -qE "^[[:space:]]*(export[[:space:]]+)?$1=" "$HEARTH_ENV"; }
# Set one non-secret NAME=VALUE in the env file, keeping every other line.
# Atomic and mode 600, the same as the file the token step writes.
set_env_value() {
  /usr/bin/python3 -I - "$HEARTH_ENV" "$1" "$2" <<'PYSET'
import os, sys
path, name, value = sys.argv[1:4]
keep = []
if os.path.exists(path):
    with open(path) as f:
        for line in f.read().splitlines():
            bare = line.strip()
            if bare.startswith("export "):
                bare = bare[7:].lstrip()
            if not bare.startswith(name + "="):
                keep.append(line)
keep.append("%s=%s" % (name, value))
os.makedirs(os.path.dirname(path), exist_ok=True)
tmp = path + ".tmp"
fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f:
    f.write("\n".join(keep) + "\n")
os.replace(tmp, path)
os.chmod(path, 0o600)
PYSET
}
# The Hugging Face CLI: on PATH, or in a Hearth venv.
find_hf() {
  local c
  for c in "$(command -v hf 2>/dev/null)" "$(command -v huggingface-cli 2>/dev/null)" "${HOME}"/.hearth/venvs/*/bin/hf; do
    [ -n "$c" ] && [ -x "$c" ] && { printf '%s\n' "$c"; return 0; }
  done
  return 1
}
# "revision<TAB>size" for a weights path, from its Live row in docs/MODELS.md.
models_row() {
  /usr/bin/python3 -I - "${ROOT}/docs/MODELS.md" "$1" <<'PYROW'
import re, sys
md, weights = sys.argv[1:3]
for line in open(md, encoding="utf-8"):
    if "](https://huggingface.co/%s)" % weights in line:
        cells = [c.strip() for c in line.split("|")]
        rev = re.search(r"@ `([0-9a-f]{7,40})`", line)
        print("%s\t%s" % (rev.group(1) if rev else "", cells[4] if len(cells) > 4 else "?"))
        break
PYROW
}

# The largest *Candidates by RAM* shortlist row at or below this machine.
# Read from docs/MODELS.md so this file does not name a model (rule 1).
suggest_unbenched() {
  local ram="$1" models="${ROOT}/docs/MODELS.md"
  [ -f "$models" ] || { echo "suggestion  docs/MODELS.md missing"; return; }
  awk -F'|' -v ram="$ram" '
    BEGIN { best = 0 }
    $0 ~ /^\| [0-9]+ GB \(/ {
      cell = $2
      gsub(/^[ \t]+|[ \t]+$/, "", cell)
      split(cell, a, " ")
      gb = a[1] + 0
      if (gb > 0 && gb <= ram + 0 && gb >= best) {
        best = gb
        label = cell
        agent = $3
        deep = $4
        load = $5
      }
    }
    END {
      if (best == 0) {
        print "suggestion  under 24 GB: no local hearth. This machine stays a client; the tunnel is the only endpoint on 127.0.0.1:1234 (README → Laptops)"
        exit
      }
      gsub(/^[ \t]+|[ \t]+$/, "", agent)
      gsub(/^[ \t]+|[ \t]+$/, "", deep)
      gsub(/^[ \t]+|[ \t]+$/, "", load)
      print "suggestion  " label " — docs/MODELS.md → Candidates by RAM (unbenched, not a role)"
      print "            main-brain: " agent
      print "            deep-brain: " deep
      print "            load: " load
      print "            hearth: this machine, 127.0.0.1:1234"
      print "            hearth-remote: optional, the other host on 127.0.0.1:1235"
    }
  ' "$models"
}

# 1. Port 1234 must be free for oMLX, or already oMLX. A client tunnel there
#    means this machine is a laptop that has not moved its tunnel yet.
if ps axww -o command= 2>/dev/null | grep -F "ssh " | grep -qF -- "-L 127.0.0.1:1234:127.0.0.1:1234"; then
  stop "this machine's hearth tunnel holds 127.0.0.1:1234. Move it first: client/install-client.sh --dual, then in a new shell ai-tunnel-stop && ai-tunnel-install. Re-run this after."
fi
ok "127.0.0.1:1234 is not held by a client tunnel"

# 2. A benched tier row for this much RAM (ADR 0032, rule 5).
ram=$(hearth_ram_gb) || { echo "could not run: cannot read RAM"; exit 2; }
roles=$(hearth_resolved_roles | awk -F'\t' '$2 == "omlx"')
if printf '%s\n' "$roles" | awk -F'\t' '$8 == "resident" && $1 !~ /edit/' | grep -q .; then
  ok "${ram} GB RAM: resident chat role found, ceiling $(hearth_gpu_ceiling_gb) GB"
else
  suggest_unbenched "$ram"
  stop "${ram} GB RAM has no benched resident chat role. The suggestion above is not installed. A row needs bench/tasks and scripts/concurrency-bench.sh on this hardware first (rule 5)."
fi

# 2b. A tier with two main-brain rows (24 GB; ADR 0057) offers both. Ask once, record
#     HEARTH_MAIN_ALT=0|1 in the env file; --main changes it later.
main_opts=$(hearth_all_rows | awk -F'\t' -v ram="$ram" '
  $1 == "main-brain" && $9 != "-" && $9 + 0 <= ram + 0 {
    if ($9 + 0 > top) { top = $9 + 0; n = 0 }
    if ($9 + 0 == top) { n++; o[n] = $3 " (" $5 " at once, " $4 " tokens each)" }
  }
  END { if (n >= 2) { print "1\t" o[1]; print "2\t" o[2] } }')
if [ -n "$main_opts" ]; then
  opt1=$(printf '%s\n' "$main_opts" | awk -F'\t' '$1 == 1 {print $2}')
  opt2=$(printf '%s\n' "$main_opts" | awk -F'\t' '$1 == 2 {print $2}')
  pick=""
  case "$MAIN_PICK" in default) pick=0 ;; alt) pick=1 ;; esac
  if [ -z "$pick" ] && ! has_env_name HEARTH_MAIN_ALT && [ "$CHECK" -eq 0 ] && [ -t 0 ]; then
    echo "This RAM tier has two main-brain choices (ADR 0057):"
    echo "  1) ${opt1}  — default"
    echo "  2) ${opt2}"
    printf 'Which one? [1/2] '
    read -r ans || ans=1
    case "$ans" in 2) pick=1 ;; *) pick=0 ;; esac
  fi
  if [ -n "$pick" ] && [ "$CHECK" -eq 0 ]; then
    set_env_value HEARTH_MAIN_ALT "$pick" || todo "could not record HEARTH_MAIN_ALT in ${HEARTH_ENV/#$HOME/~}"
  fi
  [ -n "$pick" ] || pick="$(_hearth_env_file_val HEARTH_MAIN_ALT)"
  HEARTH_MAIN_ALT="${pick:-0}"; export HEARTH_MAIN_ALT
  if [ "$HEARTH_MAIN_ALT" = "1" ]; then
    ok "main-brain: ${opt2} (alternative; scripts/install-host.sh --main default to switch)"
  else
    ok "main-brain: ${opt1} (default; scripts/install-host.sh --main alt to switch)"
  fi
  roles=$(hearth_resolved_roles | awk -F'\t' '$2 == "omlx"')
fi

# 3. oMLX installed (README → Install oMLX).
if [ -x "${HOME}/.omlx/bin/omlx" ] || [ -x "${HOME}/.omlx/venv/bin/omlx" ]; then
  ok "oMLX installed"
else
  todo "oMLX not installed — README → Install oMLX (DMG app or headless venv)"
fi
if pgrep -f omlx-server >/dev/null 2>&1 && ! nc -z 127.0.0.1 1234 >/dev/null 2>&1; then
  todo "an omlx-server is running but not on 1234 (a brew service?). Stop it first: brew services stop omlx"
fi

# 4. Weights for every role this host loads (resident and on-demand).
missing=0
while IFS="$(printf '\t')" read -r role _b _k _c _s weights _d load; do
  [ -n "$role" ] || continue
  case "$load" in edit) continue ;; esac   # edit-brain: client/edit-model.sh, not this host
  if [ -d "${HOME}/.hearth/models/${weights}" ]; then
    ok "${role}: weights present"
  elif [ "$load" = beside ] || [ "$load" = swap ]; then
    printf 'skip    %s: not installed (optional; ask-deep needs ~/.hearth/models/%s — docs/MODELS.md)\n' "$role" "$weights"
  else
    # Resident weights missing: offer the pinned revision from docs/MODELS.md.
    got=0
    info=$(models_row "$weights"); rev="${info%%	*}"; size="${info#*	}"
    hf_bin=$(find_hf || true)
    if [ "$CHECK" -eq 0 ] && [ -t 0 ] && [ -n "$hf_bin" ] && [ -n "$rev" ]; then
      printf 'Download %s @ %s (%s) from Hugging Face into ~/.hearth/models? [Y/n] ' "$weights" "$(printf '%s' "$rev" | cut -c1-7)" "$size"
      read -r ans || ans=n
      case "$ans" in
        n|N) ;;
        *) if "$hf_bin" download "$weights" --revision "$rev" --local-dir "${HOME}/.hearth/models/${weights}"; then
             ok "${role}: downloaded ${weights}"; got=1
           else
             todo "${role}: download of ${weights} failed — see the output above"
           fi ;;
      esac
    fi
    if [ "$got" -eq 0 ]; then
      if [ -z "$hf_bin" ]; then
        todo "${role}: no weights at ~/.hearth/models/${weights}, and no Hugging Face CLI — README step 4"
      else
        todo "${role}: no weights at ~/.hearth/models/${weights} — source and revision in docs/MODELS.md"
      fi
      missing=1
    fi
  fi
done <<EOF
$roles
EOF

# 5. Host token: presence and mode only.
if mode_ok "$HEARTH_ENV" && has_env_name OMLX_HOST_TOKEN; then
  ok "${HEARTH_ENV/#$HOME/~} holds OMLX_HOST_TOKEN, mode 600"
else
  todo "host token: in your own terminal, docs/RUNBOOK.md → First-time setup step 2 (writes ${HEARTH_ENV/#$HOME/~}, mode 600)"
fi

# 6. Serve, autostart, aliases. Only when nothing above needs you.
if [ "$CHECK" -eq 0 ] && [ "$rc" -eq 0 ]; then
  "${ROOT}/scripts/omlx.sh" up || todo "scripts/omlx.sh up failed — see its output"
  "${ROOT}/scripts/install-autostart.sh" --apply >/dev/null 2>&1 \
    && ok "autostart installed (com.hearth.boot)" \
    || todo "autostart: scripts/install-autostart.sh --apply failed"
  zrc="${HOME}/.zshrc"
  if grep -qF "scripts/aliases.zsh" "$zrc" 2>/dev/null; then
    ok "~/.zshrc sources scripts/aliases.zsh"
  else
    printf '\nsource %s/scripts/aliases.zsh\n' "$ROOT" >> "$zrc" && ok "added scripts/aliases.zsh to ~/.zshrc"
  fi
elif [ "$CHECK" -eq 0 ]; then
  echo "        (not starting oMLX until the TODOs above are done)"
fi
if [ "$CHECK" -eq 1 ]; then
  "${ROOT}/scripts/install-autostart.sh" --check >/dev/null 2>&1 \
    && ok "autostart installed" || todo "autostart not installed"
fi

# 7. Local search is optional. Podman or Docker. Ask only when neither
#    binary is installed. A stopped Podman machine is started, the same as
#    boot. searxng.sh up then pulls the official SearXNG image, pinned by digest, and
#    writes settings.yml. If neither API answers, turn searxng_web_search
#    off. Each client's own search stays (ADR 0055).
if ! command -v podman >/dev/null 2>&1 && ! command -v docker >/dev/null 2>&1; then
  if [ "$CHECK" -eq 1 ] || [ ! -t 0 ]; then
    echo "        Podman and Docker are not installed. Run this script in a terminal to choose one."
  else
    echo "Local search uses the official image docker.io/searxng/searxng, pinned by digest in scripts/searxng.sh."
    echo "It needs Podman or Docker. Neither is installed. Skip and clients keep their own search."
    printf 'Install Podman, Docker, or skip? [p/d/s] '
    read -r choice || choice=s
    case "$choice" in
      p|P)
        if ! command -v brew >/dev/null 2>&1; then
          todo "search: Homebrew is required to install Podman"
        elif brew install podman; then
          ok "Podman installed"
        else
          todo "search: brew install podman failed"
        fi
        ;;
      d|D)
        if ! command -v brew >/dev/null 2>&1; then
          todo "search: Homebrew is required to install Docker"
        elif brew install --cask docker; then
          ok "Docker Desktop installed"
          open -a Docker >/dev/null 2>&1 || true
        else
          todo "search: brew install --cask docker failed"
        fi
        ;;
      *)
        echo "        skipping local search"
        ;;
    esac
  fi
fi
SEARCH_ON=0
# --check changes nothing: it reports whether an engine answers now, and
# never creates or starts a Podman machine or Docker Desktop.
if [ "$CHECK" -eq 1 ]; then
  if command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
    SEARCH_ON=1
  elif command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    SEARCH_ON=1
  fi
elif command -v podman >/dev/null 2>&1; then
  if ! podman machine list --format '{{.Name}}' 2>/dev/null | grep -q .; then
    echo "        creating a Podman machine"
    podman machine init >/dev/null 2>&1 || true
  fi
  if ! podman info >/dev/null 2>&1; then
    echo "        starting Podman machine"
    podman machine start >/dev/null 2>&1 || true
    for _ in $(seq 1 30); do
      podman info >/dev/null 2>&1 && break
      sleep 1
    done
  fi
  if podman info >/dev/null 2>&1; then
    SEARCH_ON=1
  fi
fi
if [ "$CHECK" -eq 0 ] && [ "$SEARCH_ON" -eq 0 ] && command -v docker >/dev/null 2>&1; then
  if ! docker info >/dev/null 2>&1; then
    echo "        starting Docker Desktop"
    open -a Docker >/dev/null 2>&1 || true
    for _ in $(seq 1 60); do
      docker info >/dev/null 2>&1 && break
      sleep 1
    done
  fi
  if docker info >/dev/null 2>&1; then
    SEARCH_ON=1
  fi
fi
if [ "$SEARCH_ON" -eq 0 ]; then
  ok "local search off (no running Podman or Docker). searxng_web_search will be off"
elif [ "$CHECK" -eq 1 ]; then
  c="hearth-searxng"
  running=0
  if command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
    c="$(ai_container searxng)"
    [ "$(podman inspect -f '{{.State.Running}}' "$c" 2>/dev/null)" = "true" ] && running=1
  fi
  if [ "$running" -eq 0 ] && command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    [ "$(docker inspect -f '{{.State.Running}}' hearth-searxng 2>/dev/null)" = "true" ] && running=1
  fi
  if [ "$running" -eq 1 ]; then
    ok "SearXNG running on 127.0.0.1:8888"
  else
    todo "search: scripts/searxng.sh up"
  fi
else
  if up_out=$("${ROOT}/scripts/searxng.sh" up 2>&1) \
     && curl -s -m 5 -o /dev/null "http://127.0.0.1:8888/"; then
    ok "SearXNG container answering on 127.0.0.1:8888"
  else
    printf '%s\n' "$up_out" | tail -5 | sed 's/^/        /'
    todo "search: SearXNG did not come up on 127.0.0.1:8888 — scripts/searxng.sh up"
    SEARCH_ON=0
  fi
fi

# The wrapper refuses to start until this pin exists. A laptop that only
# ran this installer never had it (ADR 0045).
TOOL_ON="$SEARCH_ON"
NODE_BIN=""
if [ -x /opt/homebrew/bin/node ]; then
  NODE_BIN=/opt/homebrew/bin/node
elif command -v node >/dev/null 2>&1; then
  NODE_BIN="$(command -v node)"
fi
if [ "$TOOL_ON" -eq 1 ]; then
  node_major=0
  if [ -n "$NODE_BIN" ]; then
    node_major="$("$NODE_BIN" -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)"
  fi
  if [ "${node_major:-0}" -lt 22 ]; then
    todo "search: Node 22 or newer is required. Homebrew node is preferred"
    TOOL_ON=0
  fi
fi
PIN="${HOME}/.local/share/hearth/mcp-searxng"
PIN_ENTRY="${PIN}/node_modules/mcp-searxng/dist/cli.js"
if [ "$TOOL_ON" -eq 1 ] && [ ! -f "$PIN_ENTRY" ]; then
  if [ "$CHECK" -eq 1 ]; then
    todo "search: pinned mcp-searxng is missing. Re-run scripts/install-host.sh"
    TOOL_ON=0
  else
    mkdir -p "$PIN" || todo "search: could not create ~/.local/share/hearth/mcp-searxng"
    if [ "$rc" -eq 0 ] || [ -d "$PIN" ]; then
      if npm install --ignore-scripts --save-exact --prefix "$PIN" mcp-searxng@2.9.0 >/dev/null; then
        ok "pinned mcp-searxng 2.9.0"
      else
        todo "search: npm install of mcp-searxng@2.9.0 failed"
        TOOL_ON=0
      fi
    fi
  fi
elif [ "$TOOL_ON" -eq 1 ]; then
  ok "pinned mcp-searxng present"
fi

# 8. Advertise searxng_web_search only while a runtime is up. Plain JSON
#    only. A jsonc file is left alone.
kilo_cfg="${HOME}/.config/kilo/kilo.json"
kilo_jsonc="${HOME}/.config/kilo/kilo.jsonc"
kilo_script="${ROOT}/scripts/searxng-mcp.mjs"
cline_cfg="${HOME}/.cline/data/settings/cline_mcp_settings.json"
opencode_cfg="${HOME}/.config/opencode/opencode.json"
goose_cfg="${HOME}/.config/goose/config.yaml"
vscode_user="${HOME}/Library/Application Support/Code/User/mcp.json"
vscode_copilot="${HOME}/.copilot/mcp-config.json"
if [ -f "$kilo_jsonc" ] && [ ! -f "$kilo_cfg" ]; then
  todo "Kilo search: ${kilo_jsonc/#$HOME/~} is not plain JSON. Add the searxng block from docs/IDES.md"
elif [ "$CHECK" -eq 1 ]; then
  if [ "$SEARCH_ON" -eq 1 ]; then
    ok "local search tool will be on for clients that list it"
  else
    ok "local search tool will be off until Podman or Docker is running"
  fi
else
  # Write Kilo's config only where Kilo is installed or already configured.
  kilo_wanted=0
  if [ -d "${HOME}/.config/kilo" ] || command -v kilo >/dev/null 2>&1; then
    kilo_wanted=1
    mkdir -p "${HOME}/.config/kilo" || todo "Kilo search: could not create ~/.config/kilo"
  fi
  [ -n "$NODE_BIN" ] || NODE_BIN=/opt/homebrew/bin/node
  if /usr/bin/python3 -I - "$TOOL_ON" "$kilo_cfg" "$cline_cfg" "$opencode_cfg" "$goose_cfg" "$vscode_user" "$vscode_copilot" "$NODE_BIN" "$kilo_script" "$kilo_wanted" <<'PY'
import json, os, sys
enabled = sys.argv[1] == "1"
kilo, cline, opencode, goose, vscode_user, vscode_copilot, node, script, kilo_wanted = sys.argv[2:]

def load(path):
    with open(path) as f:
        return json.load(f)

def save(path, data):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.chmod(tmp, 0o600)
    os.replace(tmp, path)
    os.chmod(path, 0o600)

if os.path.exists(kilo) or kilo_wanted == "1":
    if os.path.exists(kilo):
        try:
            data = load(kilo)
        except Exception:
            sys.exit(3)
    else:
        data = {}
    if not isinstance(data, dict):
        sys.exit(3)
    mcp = data.get("mcp")
    if not isinstance(mcp, dict):
        mcp = {}
    mcp["searxng"] = {
        "type": "local",
        "command": [node, script],
        "enabled": enabled,
    }
    data["mcp"] = mcp
    save(kilo, data)

def patch_json(path, apply):
    if not os.path.isfile(path):
        return
    try:
        data = load(path)
    except Exception:
        sys.stderr.write("skip plain-JSON edit: %s\n" % os.path.basename(path))
        return
    if not isinstance(data, dict):
        return
    if apply(data):
        save(path, data)

def patch_cline(data):
    servers = data.get("mcpServers")
    if not isinstance(servers, dict) or "searxng" not in servers:
        return False
    entry = servers["searxng"]
    if not isinstance(entry, dict):
        return False
    entry["disabled"] = not enabled
    return True

def patch_opencode(data):
    mcp = data.get("mcp")
    if not isinstance(mcp, dict):
        return False
    servers = mcp.get("servers")
    if isinstance(servers, dict) and isinstance(servers.get("searxng"), dict):
        servers["searxng"]["enabled"] = enabled
        return True
    if isinstance(mcp.get("searxng"), dict):
        mcp["searxng"]["enabled"] = enabled
        return True
    return False

patch_json(cline, patch_cline)
patch_json(opencode, patch_opencode)

if os.path.isfile(goose):
    with open(goose) as f:
        lines = f.read().splitlines()
    start = None
    for i, line in enumerate(lines):
        if line.strip() == "searxng:":
            start = i
            break
    if start is not None:
        indent = len(lines[start]) - len(lines[start].lstrip())
        end = len(lines)
        for j in range(start + 1, len(lines)):
            raw = lines[j]
            if raw.strip() and (len(raw) - len(raw.lstrip())) <= indent:
                end = j
                break
        flag = "enabled: true" if enabled else "enabled: false"
        replaced = False
        for j in range(start + 1, end):
            if lines[j].strip().startswith("enabled:"):
                pad = lines[j][:len(lines[j]) - len(lines[j].lstrip())]
                lines[j] = pad + flag
                replaced = True
                break
        if not replaced:
            lines.insert(start + 1, (" " * (indent + 2)) + flag)
        tmp = goose + ".tmp"
        with open(tmp, "w") as f:
            f.write("\n".join(lines) + "\n")
        os.chmod(tmp, 0o600)
        os.replace(tmp, goose)

def upsert_stdio(path, key):
    if os.path.isfile(path):
        try:
            data = load(path)
        except Exception:
            sys.stderr.write("skip plain-JSON edit: %s\n" % os.path.basename(path))
            return
        if not isinstance(data, dict):
            return
    else:
        if not enabled:
            return
        data = {}
    bucket = data.get(key)
    if not isinstance(bucket, dict):
        bucket = {}
    if enabled:
        bucket["searxng"] = {
            "type": "stdio",
            "command": node,
            "args": [script],
            "tools": ["searxng_web_search"],
        }
    elif "searxng" in bucket:
        del bucket["searxng"]
    else:
        return
    data[key] = bucket
    os.makedirs(os.path.dirname(path), exist_ok=True)
    save(path, data)

upsert_stdio(vscode_user, "servers")
upsert_stdio(vscode_copilot, "mcpServers")
PY
  then
    if [ "$SEARCH_ON" -eq 1 ]; then
      ok "searxng_web_search on for Kilo and VS Code. Other clients keep an entry you already added"
    else
      ok "searxng_web_search off for Kilo and VS Code. Other clients keep their own search"
    fi
  else
    kilo_rc=$?
    if [ "$kilo_rc" -eq 3 ]; then
      todo "Kilo search: ${kilo_cfg/#$HOME/~} is not plain JSON. Add the searxng block from docs/IDES.md"
    else
      todo "Kilo search: could not write ${kilo_cfg/#$HOME/~}"
    fi
  fi
fi

# 9. Loop guard for Cline, VS Code, OpenCode and Kilo in every repo
#    (ADR 0036, 0043). Never overwrites a file it did not write.
if [ "$CHECK" -eq 1 ]; then
  "${ROOT}/scripts/install-loop-guard.sh" --check >/dev/null 2>&1 \
    && ok "loop guard installed" || todo "loop guard not installed or stale — scripts/install-loop-guard.sh"
else
  lg_out=$("${ROOT}/scripts/install-loop-guard.sh" 2>&1); lg_rc=$?
  case "$lg_rc" in
    0) ok "loop guard installed for Cline, VS Code, OpenCode and Kilo. Restart those apps" ;;
    2) todo "loop guard could not run: $(printf '%s' "$lg_out" | tail -1)" ;;
    *) printf '%s\n' "$lg_out" | tail -5 | sed 's/^/        /'
       todo "loop guard: scripts/install-loop-guard.sh refused a file it did not write" ;;
  esac
fi

# 10. GPU wired limit (sudo — printed, never run).
want=$(( $(hearth_gpu_ceiling_gb) * 1024 ))
have=$(sysctl -n iogpu.wired_limit_mb 2>/dev/null || echo 0)
[ "$have" = "$want" ] && ok "iogpu.wired_limit_mb ${have}" \
  || todo "iogpu.wired_limit_mb ${have}, want ${want}: run scripts/iogpu-wired.sh (asks for your password)"

# 11. Pins (D4). Re-record only after a re-bench (rule 6).
[ "$missing" -eq 0 ] && { "${ROOT}/scripts/pin-digests.sh" --check >/dev/null 2>&1 \
  && ok "weights match pins/digests.tsv" \
  || todo "weights differ from pins/digests.tsv — scripts/pin-digests.sh --check; re-record only after a re-bench (rule 6)"; }

# 12. Proof.
if [ "$rc" -eq 0 ]; then
  "${ROOT}/scripts/preflight.sh" >/dev/null 2>&1 && ok "preflight passes" || todo "preflight: run scripts/preflight.sh and fix each FAIL"
  "${ROOT}/scripts/healthcheck.sh" >/dev/null 2>&1 && ok "healthcheck passes" || todo "healthcheck: run scripts/healthcheck.sh"
fi

echo
echo "hearth: this machine, 127.0.0.1:1234"
if [ -f "${HOME}/.hearth-key" ]; then
  echo "hearth-remote: optional. A client key is present; keep that tunnel on 1235 (client/install-client.sh --dual, ADR 0040)."
else
  echo "hearth-remote: optional. Skip it, or add another host with client/install-client.sh --dual."
fi
exit "$rc"
