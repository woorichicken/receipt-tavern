#!/usr/bin/env node
// Minimal MCP stdio client for gnomcp: start the server, call tools, print results.
// Why: lets a script (or an agent without gnomcp registered) use the exact same
// tool surface Claude Code uses — same agent key, same audit log.
//
//   node scripts/mcp-call.mjs list
//   node scripts/mcp-call.mjs call <tool> '<json args>' [<tool> '<json args>' ...]
//
// GNOMCP_BIN overrides the server binary (default: gnomcp on PATH, then ~/go/bin/gnomcp).
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

const REQUEST_TIMEOUT_MS = 120_000;

const bin = process.env.GNOMCP_BIN
  || (existsSync(join(homedir(), 'go/bin/gnomcp')) ? join(homedir(), 'go/bin/gnomcp') : 'gnomcp');

const [mode, ...rest] = process.argv.slice(2);
if (!['list', 'call'].includes(mode) || (mode === 'call' && (rest.length === 0 || rest.length % 2 !== 0))) {
  console.error("usage: mcp-call.mjs list | call <tool> '<json>' [...]");
  process.exit(64);
}

const child = spawn(bin, [], { stdio: ['pipe', 'pipe', 'inherit'] });
let buffer = '';
let nextId = 1;
const waiting = new Map();

child.stdout.on('data', (chunk) => {
  buffer += chunk;
  let nl;
  while ((nl = buffer.indexOf('\n')) >= 0) {
    const line = buffer.slice(0, nl).trim();
    buffer = buffer.slice(nl + 1);
    if (!line) continue;
    const msg = JSON.parse(line);
    if (msg.id != null && waiting.has(msg.id)) {
      waiting.get(msg.id)(msg);
      waiting.delete(msg.id);
    }
  }
});

function request(method, params) {
  const id = nextId++;
  child.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n');
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`${method} timed out`)), REQUEST_TIMEOUT_MS);
    waiting.set(id, (msg) => { clearTimeout(timer); resolve(msg); });
  });
}

function notify(method, params) {
  child.stdin.write(JSON.stringify({ jsonrpc: '2.0', method, params }) + '\n');
}

let failed = false;
try {
  const init = await request('initialize', {
    protocolVersion: '2025-06-18',
    capabilities: {},
    clientInfo: { name: 'receipt-tavern-script', version: '0.1.0' },
  });
  if (init.error) throw new Error('initialize: ' + JSON.stringify(init.error));
  notify('notifications/initialized', {});

  if (mode === 'list') {
    const res = await request('tools/list', {});
    for (const tool of res.result.tools) console.log(tool.name);
  } else {
    for (let i = 0; i < rest.length; i += 2) {
      const name = rest[i];
      const args = JSON.parse(rest[i + 1]);
      const res = await request('tools/call', { name, arguments: args });
      console.log(`## ${name}`);
      if (res.error) { failed = true; console.log(JSON.stringify(res.error)); continue; }
      if (res.result.isError) failed = true;
      for (const part of res.result.content || []) console.log(part.type === 'text' ? part.text : JSON.stringify(part));
      if (res.result.structuredContent) console.log(JSON.stringify(res.result.structuredContent));
    }
  }
} catch (err) {
  failed = true;
  console.error(err.message);
} finally {
  child.stdin.end();
  child.kill();
}
process.exit(failed ? 1 : 0);
