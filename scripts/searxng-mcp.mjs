#!/usr/bin/env node
// stdio front for the pinned mcp-searxng (ADR 0045).
//
// Clients that cannot hide individual tools (Cline) would otherwise see
// web_url_read. This process advertises searxng_web_search only, and it
// refuses a call to anything else. It always points the child at
// http://127.0.0.1:8888. A SEARXNG_URL in the environment is ignored, so a
// client config cannot send the query to another machine or a public instance.
//
// Never npx. The child is the pinned install under ~/.local/share/hearth.

import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { existsSync } from "node:fs";
import { homedir } from "node:os";

const ALLOWED = "searxng_web_search";
const LOCAL_URL = "http://127.0.0.1:8888";
const nodeBin = process.execPath;
const nodeMajor = Number(process.versions.node.split(".")[0]);
const entry =
  homedir() +
  "/.local/share/hearth/mcp-searxng/node_modules/mcp-searxng/dist/cli.js";

if (!(nodeMajor >= 22) || !existsSync(entry)) {
  if (!(nodeMajor >= 22)) {
    process.stderr.write(
      "searxng-mcp: need Node 22 or newer. This process is " +
        process.version +
        "\n"
    );
  } else {
    process.stderr.write(
      "searxng-mcp: pinned server missing at " +
        entry +
        "\nRun scripts/install-host.sh, or the npm command in docs/LAPTOP.md. Do not use npx.\n"
    );
  }
  process.exit(1);
}

const env = { ...process.env };
for (const key of [
  "MCP_HTTP_PORT",
  "MCP_HTTP_HOST",
  "SEARXNG_URL",
  "SEARXNG_FANOUT",
  "SEARXNG_HTML_FALLBACK",
]) {
  delete env[key];
}
env.SEARXNG_URL = LOCAL_URL;
env.SEARXNG_LITE_TOOLS = "true";
env.SEARXNG_MAX_RESULTS = "10";

const child = spawn(nodeBin, [entry], {
  env,
  stdio: ["pipe", "pipe", "inherit"],
});

const pendingList = new Set();

function reply(msg) {
  process.stdout.write(JSON.stringify(msg) + "\n");
}

function forward(line) {
  child.stdin.write(line + "\n");
}

const fromClient = createInterface({ input: process.stdin });
fromClient.on("line", (line) => {
  if (!line.trim()) return;
  let msg;
  try {
    msg = JSON.parse(line);
  } catch {
    // Never pass a line the filter could not read: the child might.
    reply({
      jsonrpc: "2.0",
      id: null,
      error: { code: -32700, message: "parse error" },
    });
    return;
  }
  // One request per line. A batch (array) would carry calls past the
  // check below, so refuse it whole.
  if (!msg || typeof msg !== "object" || Array.isArray(msg)) {
    reply({
      jsonrpc: "2.0",
      id: null,
      error: { code: -32600, message: "batch or non-object requests are refused" },
    });
    return;
  }
  if (msg.method === "tools/call") {
    const name = msg.params && msg.params.name;
    if (name !== ALLOWED) {
      reply({
        jsonrpc: "2.0",
        id: msg.id ?? null,
        error: {
          code: -32601,
          message: "only searxng_web_search is enabled",
        },
      });
      return;
    }
  }
  if (
    msg &&
    msg.method === "tools/list" &&
    Object.prototype.hasOwnProperty.call(msg, "id")
  ) {
    pendingList.add(msg.id);
  }
  forward(line);
});

fromClient.on("close", () => {
  child.stdin.end();
});

const fromChild = createInterface({ input: child.stdout });
fromChild.on("line", (line) => {
  let msg;
  try {
    msg = JSON.parse(line);
  } catch {
    process.stdout.write(line + "\n");
    return;
  }
  if (
    msg &&
    Object.prototype.hasOwnProperty.call(msg, "id") &&
    pendingList.has(msg.id)
  ) {
    pendingList.delete(msg.id);
    if (msg.result && Array.isArray(msg.result.tools)) {
      msg.result.tools = msg.result.tools.filter(
        (tool) => tool && tool.name === ALLOWED
      );
      reply(msg);
      return;
    }
  }
  process.stdout.write(line + "\n");
});

child.on("exit", (code, signal) => {
  if (signal) process.exit(1);
  process.exit(code == null ? 1 : code);
});

child.on("error", (err) => {
  process.stderr.write("searxng-mcp: " + err.message + "\n");
  process.exit(1);
});
