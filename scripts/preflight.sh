#!/bin/bash
# Read-only. Changes nothing. Run after any edit to config/roles.tsv, the
# scripts, or oMLX's settings — and before trusting a healthcheck.
#
#   scripts/preflight.sh
#
# Static checks: repo integrity, config/roles.tsv ↔ docs/MODELS.md, rule 1
# (model names in two files only), oMLX's saved server settings, where
# secrets live, weight drift (D4), autostart, shell hygiene. The live checks
# (what actually answers, on which interface) are scripts/healthcheck.sh.
#
# Exit 0 clean, 1 a real problem, 2 a check could not run.

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "${ROOT}/scripts/lib.sh"
ROLES="${ROOT}/config/roles.tsv"
MODELS_MD="${ROOT}/docs/MODELS.md"

pass=0; warn=0; fail=0; err=0
ok()   { printf '  \033[32mOK\033[0m    %s\n' "$1"; pass=$((pass+1)); }
wrn()  { printf '  \033[33mWARN\033[0m  %s\n' "$1"; warn=$((warn+1)); }
bad()  { printf '  \033[31mFAIL\033[0m  %s\n' "$1"; fail=$((fail+1)); }
# ERROR = the check could not run. Distinct from FAIL, which means it ran and
# found a problem. Conflating them turns a missing tool into a fake finding.
er()   { printf '  \033[35mERROR\033[0m %s\n' "$1"; err=$((err+1)); }
hdr()  { printf '\n\033[1m%s\033[0m\n' "$1"; }

# ---------------------------------------------------------------- integrity
hdr "Repo integrity"
missing=""
for r in $(grep -rhoE 'scripts/[a-z-]+\.(sh|zsh)' "$ROOT/docs" "$ROOT/scripts" "$ROOT/CLAUDE.md" "$ROOT/README.md" \
             --exclude-dir=decisions --exclude-dir=__pycache__ --exclude=DISTRIBUTED.md --exclude=HISTORY.md --exclude=MIGRATION-LMSTUDIO.md \
             --exclude=PLAN.md --exclude=COMPARISON.md --exclude=SUMMARY-EMAIL.md --exclude=MLX-BENCH.md \
             --exclude=LAPTOP.md --exclude=CLAUDE-PROJECT.md 2>/dev/null | sort -u); do
  [ -f "${ROOT}/${r}" ] || missing="${missing} ${r}"
done
for p in config/roles.tsv docs/MODELS.md bench/tasks docs/decisions pins/digests.tsv; do
  [ -e "${ROOT}/${p}" ] || missing="${missing} ${p}"
done
[ -z "$missing" ] && ok "all referenced scripts and paths exist" || bad "referenced but missing:${missing}"
not_exec=""
for r in "$ROOT"/scripts/*.sh; do
  [ -x "$r" ] || not_exec="${not_exec} $(basename "$r")"
done
[ -z "$not_exec" ] && ok "every script in scripts/ is executable" || bad "present but not executable:${not_exec}"

# ---------------------------------------------------------------- tooling
hdr "Tooling"
omlx_bin=""
for c in /opt/homebrew/bin/omlx "${HOME}/.omlx/bin/omlx" "${HOME}/.omlx/venv/bin/omlx"; do
  [ -x "$c" ] && omlx_bin="$c" && break
done
[ -n "$omlx_bin" ] || omlx_bin="$(command -v omlx 2>/dev/null || true)"
[ -n "$omlx_bin" ] && [ -x "$omlx_bin" ] && ok "omlx at ${omlx_bin}" || er "omlx not installed — scripts/omlx.sh up cannot serve"
[ -x /usr/bin/python3 ] && ok "python3 (stdlib only)" || er "/usr/bin/python3 missing"

# ---------------------------------------------------------------- roles.tsv
hdr "config/roles.tsv"
if [ ! -f "$ROLES" ]; then
  er "config/roles.tsv missing"
else
  probs=$(awk -F'\t' '
    /^[[:space:]]*(#|$)/ {next}
    { n++ }
    NF != 9 { print "line " NR ": " NF " columns, want 9 (role backend model_key ctx slots weights draft load min_ram)"; next }
    $7 != "mtp" && $7 != "-" { print $1 ": draft must be mtp or -" }
    $2 == "omlx" && $8 != "resident" && $8 != "beside" && $8 != "swap" && $8 != "edit" { print $1 ": load must be resident, beside, swap or edit" }
    $2 != "omlx" && $8 != "-" { print $1 ": load must be - on a cloud row" }
    $2 == "omlx" && $9 !~ /^[0-9]+$/ { print $1 ": min_ram must be an integer GB on an omlx row (ADR 0032)" }
    $2 != "omlx" && $9 != "-" { print $1 ": min_ram must be - on a cloud row" }
    $2 == "omlx" && $8 == "resident" { res++ }
    END { if (n > 0 && res == 0) print "no resident omlx role — nothing would serve at boot" }
    # One alternative per role per tier (ADR 0057); a third row is an error.
    seen[$1 "@" $9]++ == 2 { print "more than two rows for role " $1 " at min_ram " $9 }
    seen[$1 "@" $9] == 2 && $1 != "main-brain" { print "second row for " $1 " at min_ram " $9 " — only main-brain has an alternative" }
    $2 != "omlx" && $2 != "gemini" { print $1 ": backend \"" $2 "\" is not omlx or an explicit cloud backend (gemini)" }
    $2 == "omlx" && ($4 !~ /^[0-9]+$/ || $5 !~ /^[0-9]+$/) { print $1 ": ctx/slots must be integers" }
    $2 == "omlx" && $1 !~ /-brain$/ { print $1 ": an omlx row must be a *-brain role" }
    $2 != "omlx" && $1 ~ /-brain$/ { print $1 ": a *-brain role on a cloud backend — rule 2/3" }
    $3 ~ /:\/\// || $6 ~ /:\/\// { print $1 ": URL in roles.tsv — :1234 must never front a remote model" }
    END { if (n == 0) print "no rows" }' "$ROLES")
  if [ -z "$probs" ]; then
    ok "well-formed; backends omlx/gemini only; *-brain only on omlx"
    tiers=$(hearth_all_rows | awk -F'\t' '$9 != "-" {print $9}' | sort -nu | tr '\n' ' ')
    ok "tiers with rows (GB RAM): ${tiers}"
  else
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      bad "$l"
    done <<EOF
$probs
EOF
  fi

  host_ram=$(hearth_ram_gb || echo ?)
  if hearth_resident_roles | awk -F'\t' '$1 !~ /edit/' | grep -q .; then
    ok "this host (${host_ram} GB) resolves: $(hearth_resolved_roles | awk -F'\t' '$2 == "omlx" {printf "%s=%s ", $1, $8}')"
  else
    bad "no resident chat role fits this host (${host_ram} GB) — omlx.sh up will refuse (ADR 0032)"
  fi
  # ADR 0057: a tier may offer two main-brain rows; say which one is in use.
  main_alt="${HEARTH_MAIN_ALT:-$(_hearth_env_file_val HEARTH_MAIN_ALT)}"
  main_rows=$(hearth_all_rows | awk -F'\t' -v ram="$host_ram" '
    $1 == "main-brain" && $9 != "-" && $9 + 0 <= ram + 0 { n[$9]++; if ($9 + 0 > top) top = $9 + 0 }
    END { print n[top] + 0 }')
  if [ "${main_rows:-0}" -ge 2 ]; then
    if [ "$main_alt" = "1" ]; then
      ok "main-brain: this tier's alternative row (HEARTH_MAIN_ALT=1, ADR 0057)"
    else
      ok "main-brain: this tier's default row; the alternative is HEARTH_MAIN_ALT=1 (ADR 0057)"
    fi
  elif [ "$main_alt" = "1" ]; then
    wrn "HEARTH_MAIN_ALT=1, but this tier has one main-brain row — the setting does nothing here"
  fi
  # ADR 0054: a host pin changes the boot resident. Clients default to
  # main-brain (ADR 0048), so say so. The value is a role name, not a secret.
  ovr="${HEARTH_RESIDENT_OVERRIDE:-$(_hearth_env_file_val HEARTH_RESIDENT_OVERRIDE)}"
  if [ -n "$ovr" ] && [ "$ovr" != "main-brain" ]; then
    wrn "HEARTH_RESIDENT_OVERRIDE=${ovr} (ADR 0054): boot resident is ${ovr}, main-brain is swap — clients that default to main-brain are not served by it"
  fi

  while IFS="$(printf '\t')" read -r role _ _ _ _ w; do
    [ -n "$role" ] || continue
    if [ -e "$HOME/.hearth/models/${w}" ]; then
      ok "${role}: weights on disk"
    elif hearth_role_optional "$role"; then
      case "$(hearth_role_load "$role")" in
        edit) wrn "${role}: not installed (optional; laptop edit prediction, client/edit-model.sh)" ;;
        *)    wrn "${role}: not installed (optional) — ask-deep cannot load until ${w} is under ~/.hearth/models" ;;
      esac
    else
      bad "${role}: weights path ${w} missing under ~/.hearth/models"
    fi
  done <<EOF
$(hearth_roles omlx)
EOF

  # Rule 1: every concrete name in roles.tsv, every tier, is in MODELS.md
  # and nowhere else.
  while IFS="$(printf '\t')" read -r role _ key _ _ w; do
    [ -n "$role" ] || continue
    grep -qF "$key" "$MODELS_MD" && ok "${role}: ${key} documented in MODELS.md" || bad "${role}: ${key} not in docs/MODELS.md (update both together)"
    # docs/decisions keeps history; MODELS.md is the other allowed file.
    leaks=$(grep -rlF "$key" "$ROOT/scripts" "$ROOT/client" "$ROOT/bench/tasks" "$ROOT/CLAUDE.md" "$ROOT/README.md" \
              "$ROOT/docs" "$ROOT/.claude" "$ROOT/rules" "$ROOT/pins/digests.tsv" 2>/dev/null \
      | grep -v -e '/pins/digests.tsv$' -e '/docs/MODELS.md$' -e '/docs/decisions/' | sed "s|^$ROOT/||" | tr '\n' ' ')
    [ -z "$leaks" ] && ok "${role}: model key is not hardcoded in scripts, client, docs, skills or bench tasks (pins/digests.tsv may record it)" \
                     || bad "rule 1: ${key} also named in ${leaks}"
  done <<EOF
$(hearth_all_rows | awk -F'\t' '!seen[$3]++')
EOF
fi

# ---------------------------------------------------------------- server settings
hdr "oMLX saved server settings"
OMLX_SETTINGS="$HOME/.omlx/settings.json"
if [ ! -f "$OMLX_SETTINGS" ]; then
  er "${OMLX_SETTINGS} missing — scripts/omlx.sh up writes it"
else
  # Print bind, port, cors, fallback only. The file also holds the API key.
  eval "$(/usr/bin/python3 -I -c '
import json, shlex, sys
d = json.load(open(sys.argv[1]))
s = d.get("server") or {}
cors = s.get("cors_origins")
fb = (d.get("model") or {}).get("model_fallback")
print("omlx_host=%s" % shlex.quote(str(s.get("host") or "")))
print("omlx_port=%s" % shlex.quote(str(s.get("port") or "")))
print("omlx_cors=%s" % shlex.quote("off" if cors == [] else "on"))
print("omlx_fallback=%s" % shlex.quote("off" if fb is False else "on"))
g = (d.get("memory") or {}).get("memory_guard_custom_ceiling_gb")
print("omlx_guard=%s" % shlex.quote("%g" % g if isinstance(g, (int, float)) else ""))
' "$OMLX_SETTINGS")"
  [ "$omlx_host" = "127.0.0.1" ] && ok "bind ${omlx_host}" || bad "bind ${omlx_host:-?}, want 127.0.0.1"
  [ "$omlx_port" = "$HEARTH_PORT" ] && ok "port ${HEARTH_PORT}" || bad "port ${omlx_port}, want ${HEARTH_PORT}"
  [ "$omlx_cors" = "off" ] && ok "CORS off" || bad "CORS on — any website you visit could call the server"
  [ "$omlx_fallback" = "off" ] && ok "model fallback off" || bad "model fallback on — an unknown name can be answered by another model"
  if want_gb=$(hearth_gpu_ceiling_gb); then
    [ "$omlx_guard" = "$want_gb" ] && ok "memory guard ${omlx_guard} GB (RAM minus ${HEARTH_OS_RESERVE_GB})" \
      || wrn "memory guard ${omlx_guard:-unset} GB, want ${want_gb} — scripts/omlx.sh up rewrites it (ADR 0031)"
  fi
fi

# ---------------------------------------------------------------- GPU envelope
hdr "GPU envelope"
if want_gb=$(hearth_gpu_ceiling_gb); then
  wired=$(/usr/sbin/sysctl -n iogpu.wired_limit_mb 2>/dev/null || true)
  want_mb=$(( want_gb * 1024 ))
  if [ "$wired" = "$want_mb" ]; then
    ok "iogpu.wired_limit_mb ${wired} ($(hearth_ram_gb) GB RAM minus ${HEARTH_OS_RESERVE_GB})"
  else
    wrn "iogpu.wired_limit_mb ${wired:-?}, want ${want_mb} — scripts/iogpu-wired.sh (0 is the macOS default, ~75% of RAM)"
  fi
  case "$(hearth_role_load deep-brain)" in
    beside) ok "deep-brain loads beside the resident agent (ceiling ${want_gb} GB)" ;;
    swap)   ok "deep-brain evicts the current agent for its session (ceiling ${want_gb} GB)" ;;
    *)      ok "no deep-brain row for this tier" ;;
  esac
else
  er "cannot read hw.memsize"
fi

# ---------------------------------------------------------------- secrets
hdr "Secrets"
if [ -f "$HEARTH_ENV" ]; then
  mode=$(stat -f '%Lp' "$HEARTH_ENV")
  [ "$mode" = "600" ] && ok "${HEARTH_ENV} is mode 600" || bad "${HEARTH_ENV} is mode ${mode}, want 600"
  # Same parse as ai_load_env: optional whitespace and export, one layer of quotes.
  tokline=$(grep -E '^[[:space:]]*(export[[:space:]]+)?OMLX_HOST_TOKEN=' "$HEARTH_ENV" | tail -1 || true)
  tok="${tokline#*=}"
  tok="${tok%\"}"; tok="${tok#\"}"; tok="${tok%\'}"; tok="${tok#\'}"
  case "$tok" in
    '') bad "OMLX_HOST_TOKEN not set" ;;
    *...|*CHANGEME*) bad "OMLX_HOST_TOKEN is a placeholder" ;;
    *) ok "OMLX_HOST_TOKEN set" ;;
  esac
  # Name match only; the value is never read (rule 11).
  if grep -qE '^[[:space:]]*(export[[:space:]]+)?(GOOGLE_API_KEY|GEMINI_API_KEY)=' "$HEARTH_ENV"; then
    bad "a Google key is still in ${HEARTH_ENV} — cloud is client-only (ADR 0038); delete that line and revoke the key"
  else
    ok "no cloud key on the host (ADR 0038)"
  fi
else
  bad "${HEARTH_ENV} missing"
fi
exported=""
for f in "$HOME/.zshenv" "$HOME/.zshenv.local" "$HOME/.zprofile" "$HOME/.zshrc" "$HOME/.bash_profile" "$HOME/.profile"; do
  [ -f "$f" ] || continue
  grep -qE '^[[:space:]]*export[[:space:]]+(GOOGLE_API_KEY|GEMINI_API_KEY|OPENAI_API_KEY|ANTHROPIC_API_KEY|OPENROUTER_API_KEY|OMLX_HOST_TOKEN|LMSTUDIO_[A-Z_]*TOKEN)=' "$f" \
    && exported="${exported} ${f/#$HOME/~}"
done
[ -z "$exported" ] && ok "no provider key or host token exported from shell startup files" \
                   || bad "provider key exported into every shell by:${exported} — move it to ${HEARTH_ENV}"
tracked=$(git -C "$ROOT" ls-files 2>/dev/null | grep -E '(^|/)\.env$|\.key$|\.pem$|(^|/)env$' || true)
[ -z "$tracked" ] && ok "no env/key files tracked in git" || bad "tracked secret-looking files: ${tracked}"

# ---------------------------------------------------------------- drift
hdr "Weight drift (D4)"
out=$("${ROOT}/scripts/pin-digests.sh" --check 2>&1); rc=$?
case "$rc" in
  0) ok "weights match pins/digests.tsv (fast check; --check --deep re-hashes)" ;;
  1)
    n=0
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      bad "$l"
      n=$((n+1))
    done <<EOF
$(printf '%s\n' "$out" | grep DRIFT || true)
EOF
    [ "$n" -gt 0 ] || bad "weight drift (pin-digests exited 1)"
    ;;
  *) er "pin-digests could not run: $(printf '%s' "$out" | tail -1)" ;;
esac

# ---------------------------------------------------------------- zed labels
hdr "Zed labels"
zs=$("${ROOT}/scripts/zed-sync.sh" --check 2>&1); zrc=$?
case "$zrc" in
  0) ok "Zed model labels match roles.tsv (scripts/zed-sync.sh)" ;;
  1) wrn "Zed labels out of date: $(printf '%s' "$zs" | grep -E 'DRIFT|MISSING|skip' | head -1) — scripts/zed-sync.sh (remote entries: by hand)" ;;
  *) wrn "zed-sync could not run: $(printf '%s' "$zs" | tail -1)" ;;
esac

# ---------------------------------------------------------------- vs code, cline
hdr "VS Code and loop guard (ADR 0036, 0043)"
vs=$("${ROOT}/scripts/vscode-check.sh" 2>&1); vrc=$?
case "$vrc" in
  0) ok "VS Code settings checked (scripts/vscode-check.sh)" ;;
  1) wrn "VS Code: $(printf '%s' "$vs" | grep FAIL | head -1 | sed 's/^FAIL *//') — scripts/vscode-check.sh" ;;
  *) ok "VS Code not set up here (skipped)" ;;
esac
"${ROOT}/scripts/loop-guard.sh" --self-test >/dev/null 2>&1 \
  && ok "loop guard self-test passes" \
  || bad "loop guard self-test fails — scripts/loop-guard.sh --self-test"

# ---------------------------------------------------------------- autostart
hdr "Autostart"
"${ROOT}/scripts/install-autostart.sh" --check >/dev/null 2>&1 \
  && ok "launchd agent $(ai_boot_label) installed and loaded" \
  || wrn "autostart not installed or last run failed — scripts/install-autostart.sh --check"

# ---------------------------------------------------------------- retired daemons (ADR 0052)
hdr "Retired daemons"
for retired in com.hearth.swap com.hearth.model-proxy; do
  if [ -f "$HOME/Library/LaunchAgents/${retired}.plist" ]; then
    bad "${retired} is still installed (removed by ADR 0052) — scripts/install-autostart.sh --apply"
  else
    ok "${retired} not installed"
  fi
done
# A nohup swapd never had a plist, so check the ports too. On a dual machine
# :1235 is the tunnel; :1236 and :1238 belong to nothing now.
for port in 1236 1238; do
  if nc -z 127.0.0.1 "$port" >/dev/null 2>&1; then
    bad "something still listens on retired :${port} (ADR 0052) — scripts/install-autostart.sh --apply, or lsof -nP -iTCP:${port} -sTCP:LISTEN"
  else
    ok "nothing on retired :${port}"
  fi
done
if [ -f "$HOME/.ssh/authorized_keys" ] \
   && grep -E 'hearth-tunnel-' "$HOME/.ssh/authorized_keys" | grep -F 'permitopen="127.0.0.1:1236"' >/dev/null 2>&1; then
  wrn "tunnel keys still permit a forward to :1236 — scripts/client-setup.sh --update-keys"
fi

# ---------------------------------------------------------------- hygiene
hdr "Hygiene"
crlf=$(find "$ROOT/scripts" "$ROOT/client" "$ROOT/config" -type f \( -name '*.sh' -o -name '*.zsh' -o -name '*.tsv' \) -exec file {} \; 2>/dev/null | grep -c CRLF || true)
[ "$crlf" -eq 0 ] && ok "no CRLF line endings in scripts/client/config" \
                  || bad "${crlf} file(s) have CRLF — breaks shebangs and launchd"
# Retired role names (ADR 0039). History keeps them; live files must not.
# Independent of the CRLF check: ok/bad return 0, so chaining them hides one.
old=$(git -C "$ROOT" grep -lE '(^|[^-[:alnum:]_])local-(main|deep|edit)([^[:alnum:]_]|$)' -- . \
  ':!bench/results' ':!docs/decisions' ':!research_notes' ':!docs/HISTORY.md' \
  ':!docs/MIGRATION-LMSTUDIO.md' ':!docs/SUMMARY-EMAIL.md' ':!docs/REVIEW-HANDOFF.md' \
  ':!scripts/preflight.sh' 2>/dev/null | tr '\n' ' ' || true)
[ -z "$old" ] && ok "no retired local-* role names in live files (ADR 0039)" \
              || bad "retired role names (local-main/deep/edit) in: ${old}— use main-brain/deep-brain/edit-brain"

# macOS /bin/bash is 3.2. --exclude this file: it contains the patterns.
bash4=$(grep -lnE 'declare -A|local -A|mapfile|readarray|\$\{[A-Za-z_]+\^\^|\$\{[A-Za-z_]+,,' \
          "$ROOT"/scripts/*.sh "$ROOT"/client/*.sh 2>/dev/null \
        | grep -v 'preflight\.sh$' | xargs -n1 basename 2>/dev/null | tr '\n' ' ')
[ -z "$bash4" ] && ok "no bash 4+ syntax (macOS /bin/bash is 3.2)" || bad "bash 4+ syntax in: ${bash4}"

# Unguarded empty-array expansion is fatal under `set -u` on bash 3.2 only.
# Per line: a guarded expansion elsewhere in the file does not cover this one.
unguarded=$(grep -nE '"\$\{[A-Za-z_]+\[@\]\}"' "$ROOT"/scripts/*.sh "$ROOT"/client/*.sh 2>/dev/null \
            | grep -v -e '/preflight\.sh:' -e '\[@\]+' \
            | sed -E "s|^$ROOT/||; s|^([^:]+:[0-9]+):.*|\\1|" | tr '\n' ' ')
[ -z "$unguarded" ] && ok "array expansions guarded" || wrn "possibly unguarded array expansion in: ${unguarded} — use \${arr[@]+\"\${arr[@]}\"}"

# ---------------------------------------------------------------- verdict
printf '\n\033[1m%d passed, %d warnings, %d failures, %d errors\033[0m\n' "$pass" "$warn" "$fail" "$err"
if [ "$err" -gt 0 ]; then
  echo "ERRORS mean checks could not run, not that anything is wrong — this report is incomplete."
  exit 2
fi
[ "$fail" -gt 0 ] && exit 1
exit 0
