#!/bin/bash
# Bring local inference up after login. Called by the launchd agent that
# scripts/install-autostart.sh installs, and safe to run by hand.
#
#   scripts/boot.sh
#
# What actually needs help (ADR 0026):
#
#   oMLX        serves main-brain on 127.0.0.1 from ~/.hearth/models.
#               scripts/omlx.sh up. scripts/omlx.sh down stops it
#               and leaves the port empty.
#   Podman      the VM does not start itself; container restart policies only
#               apply once it is up. SearXNG lives there. Open WebUI was
#               removed (ADR 0044); a leftover container is stopped.
#
# Always 127.0.0.1. D8 is an SSH tunnel; there is no LAN bind switch.
# launchd does not retry a failed boot: a Podman failure must not
# restart the server in a loop.
#
# Exit 0 serving with roles loaded, 1 something failed, 2 could not run.

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "${ROOT}/scripts/lib.sh"

log() { printf '%s [hearth boot] %s\n' "$(date '+%Y-%m-%dT%H:%M:%S')" "$1"; }
rc=0

# ---------------------------------------------------------------- oMLX
log "starting oMLX"
if "${ROOT}/scripts/omlx.sh" up; then
  log "oMLX on 127.0.0.1:${HEARTH_PORT}"
else
  log "FAILED: scripts/omlx.sh up"
  exit 1
fi
wan=$(hearth_wan_binds "$HEARTH_PORT")
if [ -n "$wan" ]; then
  log "FAILED: :${HEARTH_PORT} is not loopback-only:${wan}"
  rc=1
fi

# ---------------------------------------------------------------- search
# Podman or Docker. Neither is required. A missing runtime leaves local
# search off. Client search stays as the client set it (ADR 0055).
search_up=0
if command -v podman >/dev/null 2>&1; then
  if ! podman info >/dev/null 2>&1; then
    log "starting podman machine"
    podman machine start >/dev/null 2>&1 || true
  fi
  ready=0
  for _ in $(seq 1 60); do
    podman info >/dev/null 2>&1 && { ready=1; break; }
    sleep 1
  done
  if [ "$ready" -eq 1 ]; then
    if "${ROOT}/scripts/searxng.sh" up; then
      log "SearXNG on 127.0.0.1:8888"
      search_up=1
    else
      log "FAILED: scripts/searxng.sh up"
      rc=1
    fi
    c="$(ai_container webui)"
    if podman container exists "$c" 2>/dev/null \
      && [ "$(podman inspect -f '{{.State.Running}}' "$c" 2>/dev/null)" = "true" ]; then
      if podman stop "$c" >/dev/null 2>&1; then
        log "${c}: stopped (Open WebUI removed, ADR 0044)"
      else
        log "${c}: FAILED to stop"
        rc=1
      fi
    fi
  else
    log "podman API unreachable"
  fi
fi
if [ "$search_up" -eq 0 ] && command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  if "${ROOT}/scripts/searxng.sh" up; then
    log "SearXNG on 127.0.0.1:8888"
  else
    log "FAILED: scripts/searxng.sh up"
    rc=1
  fi
elif [ "$search_up" -eq 0 ] && ! command -v podman >/dev/null 2>&1 && ! command -v docker >/dev/null 2>&1; then
  log "no Podman or Docker — local search stays off"
fi

[ "$rc" -eq 0 ] && log "up" || log "finished with failures"
exit "$rc"
