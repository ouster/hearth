#!/bin/bash
# SearXNG — self-hosted metasearch, so local models can do web RAG.
#
#   scripts/searxng.sh up | down | status | logs | test | destroy
#
# PRIVACY, read this before enabling.
#
# This instance runs on the host and queries Google, Bing and DuckDuckGo
# itself, so those engines see this machine's ISP address. They do not see
# a browser cookie or a signed-in account, and the query is not added to
# one. A public SearXNG instance would hide that address and give the query
# to its operator. See docs/ROUTING.md.
#
# It does NOT make search private. The QUERY still leaves this machine and
# reaches upstream engines. The conversation, your documents and the model stay
# local; the search terms do not.
#
# So: leave web search off on a conversation that holds personal information.
# An agent can read a file and place a name or address into the next query.
# "Summarise this document" stays local; "search for <person> <address>"
# sends those terms out. See docs/ROUTING.md.

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "${ROOT}/scripts/lib.sh"
# Pinned by digest: the multi-arch index behind :latest, read 2026-11-29.
# To update: read the new digest, re-run the search check, change this line.
# An existing container keeps its image until it is removed and re-created.
IMAGE=docker.io/searxng/searxng@sha256:cf1291dbfb8f21585ebbaeb2665d5ecd10431c62cbbcf6503301f362a9c3f6db
PORT=8888

# Podman first when its API answers. Otherwise Docker. Both are optional.
CTR=""
if command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
  CTR=podman
elif command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  CTR=docker
fi
if [ -z "$CTR" ]; then
  echo "SearXNG needs Podman or Docker, and that program has to be running."
  echo "Both are optional. Without one, clients keep only their own search."
  echo "Podman: brew install podman && podman machine init && podman machine start"
  echo "Docker: start Docker Desktop, then run this script again."
  exit 1
fi
if [ "$CTR" = podman ]; then
  NAME="$(ai_container searxng)"
  VOLUME="$(ai_volume searxng-config)"
else
  NAME="hearth-searxng"
  VOLUME="hearth-searxng"
fi

ctr_volume() {
  if [ "$CTR" = podman ]; then
    podman volume exists "$VOLUME" 2>/dev/null || podman volume create "$VOLUME" >/dev/null
  elif ! docker volume inspect "$VOLUME" >/dev/null 2>&1; then
    docker volume create "$VOLUME" >/dev/null
  fi
}
ctr_exists() {
  if [ "$CTR" = podman ]; then
    podman container exists "$NAME" 2>/dev/null
  else
    docker container inspect "$NAME" >/dev/null 2>&1
  fi
}

case "${1:-status}" in
  up)
    ctr_volume

    if ctr_exists; then
      "$CTR" start "$NAME" >/dev/null && echo "started existing ${NAME} (${CTR})"
    else
      # 127.0.0.1 only. Not the LAN. Official image, not a Hearth build.
      echo "pulling official image ${IMAGE}"
      "$CTR" pull "$IMAGE" >/dev/null
      "$CTR" run -d \
        --name "$NAME" \
        --restart unless-stopped \
        -p "127.0.0.1:${PORT}:8080" \
        -e "BASE_URL=http://127.0.0.1:${PORT}/" \
        -e "INSTANCE_NAME=hearth" \
        -v "${VOLUME}:/etc/searxng" \
        "$IMAGE" >/dev/null
      echo "created ${NAME}"
      sleep 6
    fi

    # The Zed MCP and `test` need the json format. SearXNG ships json DISABLED and returns
    # 403 Forbidden for it — which reads like an auth problem and is not.
    #
    # The generated settings.yml is minimal (use_default_settings + a secret),
    # with no `formats:` key to patch and an existing `server:` block that a
    # naive append would duplicate, breaking the YAML. So rewrite the file
    # wholesale, carrying the generated secret_key across.
    if "$CTR" exec "$NAME" grep -qE '^\s+- json\s*$' /etc/searxng/settings.yml 2>/dev/null; then
      echo "  json format already enabled"
    else
      echo "  writing settings.yml (json on, limiter off)"

      SECRET=$("$CTR" exec "$NAME" sh -c \
        "grep -oE 'secret_key: *\"?[^\"]+\"?' /etc/searxng/settings.yml | head -1 | sed -E 's/secret_key: *\"?([^\"]+)\"?/\1/'" 2>/dev/null)
      if [ -z "${SECRET:-}" ]; then
        SECRET=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')
        echo "  no existing secret found — generated a new one"
      fi

      # Secret goes in as data (argv), not through an unquoted heredoc. A value
      # containing $(...) or backticks must not be executed by this shell.
      /usr/bin/python3 -I -c '
import json, sys
secret = json.dumps(sys.argv[1])
sys.stdout.write("""# Managed by ~/dev/hearth/scripts/searxng.sh — regenerated on up.
use_default_settings: true

server:
  secret_key: %s
  # Bound to 127.0.0.1 only, single user, so the bot limiter has nothing to
  # protect against and would otherwise reject API calls that are not a browser.
  limiter: false
  image_proxy: true

search:
  # json is what the Zed MCP and scripts/searxng.sh test require. Without it SearXNG answers 403.
  formats:
    - html
    - json
""" % secret)
' "$SECRET" | "$CTR" exec -i "$NAME" sh -c 'cat > /etc/searxng/settings.yml'
      "$CTR" restart "$NAME" >/dev/null
      printf '  restarting'
      for _ in $(seq 1 20); do
        curl -s -m 2 -o /dev/null "http://127.0.0.1:${PORT}/" && break
        printf '.'; sleep 1
      done
      echo
    fi

    # Editors use 127.0.0.1:8888 (ADR 0045). A Podman VM also joins the
    # hearth network. Docker publishes the port itself.
    if [ "$CTR" = podman ]; then
      hearth_podman_connect "$NAME"
    fi

    printf 'waiting'
    for _ in $(seq 1 20); do
      curl -s -m 2 -o /dev/null "http://127.0.0.1:${PORT}/" && break
      printf '.'; sleep 1
    done
    echo " — up on 127.0.0.1:${PORT}"
    echo
    echo "Now: scripts/searxng.sh test"
    # Best effort, in the background: snapshot the running image for Snyk.
    "${ROOT}/scripts/snyk-monitor.sh" searxng >>"$HOME/Library/Logs/hearth-snyk.log" 2>&1 &
    ;;

  test)
    echo "Querying SearXNG for a json response..."
    out=$(curl -s -m 20 "http://127.0.0.1:${PORT}/search?q=test&format=json" 2>/dev/null)
    if printf '%s' "$out" | head -c 1 | grep -q '{'; then
      n=$(printf '%s' "$out" | python3 -c 'import sys,json; print(len(json.load(sys.stdin).get("results",[])))' 2>/dev/null || echo "?")
      echo "  OK — json works, ${n} results"
      echo "  Zed's SearXNG MCP can use this."
    elif printf '%s' "$out" | grep -qi '403\|forbidden'; then
      echo "  FAILED — 403 Forbidden."
      echo
      echo "  This is SearXNG refusing the json FORMAT, not an auth problem."
      echo "  Either json is still missing from settings.yml, or the bot limiter"
      echo "  is rejecting a non-browser request."
      echo
      echo "  Current settings.yml:"
      "$CTR" exec "$NAME" cat /etc/searxng/settings.yml 2>/dev/null | sed 's/^/    /'
      echo
      echo "  Re-run 'scripts/searxng.sh up' to rewrite it, or edit by hand and"
      echo "  ensure BOTH of these are present:"
      echo "    server:  { limiter: false }"
      echo "    search:  { formats: [html, json] }"
      exit 1
    else
      echo "  FAILED — unexpected response:"
      printf '%s' "$out" | head -c 300 | sed 's/^/    /'
      exit 1
    fi
    ;;

  down)   "$CTR" stop "$NAME" >/dev/null && echo "stopped" ;;
  status) "$CTR" ps -a --filter "name=${NAME}" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" ;;
  logs)   "$CTR" logs -f "$NAME" ;;
  destroy)
    "$CTR" rm -f "$NAME" >/dev/null 2>&1 || true
    "$CTR" volume rm "$VOLUME" >/dev/null 2>&1 || true
    echo "gone"
    ;;
  *) echo "usage: $0 {up|test|down|status|logs|destroy}"; exit 1 ;;
esac
