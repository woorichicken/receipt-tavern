// Gas per Record on a local gnoland node, through gnomcp (profile "local", built-in test1 key).
// usage: node scripts/bench-gas.mjs <realm dir> <full deploy path> <N>
// OPEN=1 first opens the 'bench' event with a deadline a year ahead (v4+), so every Record also updates its counters.
// Start the node first: gnoland start -lazy -skip-genesis-sig-verification -skip-failing-genesis-txs
import { spawn } from 'node:child_process';
import { readFileSync, readdirSync } from 'node:fs';
const [dir, name, nStr] = process.argv.slice(2);
const c = spawn(process.env.HOME + '/go/bin/gnomcp', [], { stdio: ['pipe', 'pipe', 'ignore'] });
let buf = '', id = 1; const wait = new Map();
c.stdout.on('data', d => { buf += d; let i; while ((i = buf.indexOf('\n')) >= 0) { const l = buf.slice(0, i); buf = buf.slice(i + 1); try { const m = JSON.parse(l); if (wait.has(m.id)) { wait.get(m.id)(m); wait.delete(m.id); } } catch {} } });
const req = (method, params) => new Promise(r => { const k = id++; wait.set(k, r); c.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: k, method, params }) + '\n'); });
await req('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'b', version: '0' } });
c.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
const files = readdirSync(dir).filter(f => f.endsWith('.gno') && !f.endsWith('_test.gno')).map(f => ({ name: f, body: readFileSync(dir + '/' + f, 'utf8') }));
const dep = await req('tools/call', { name: 'gno_addpkg', arguments: { profile: 'local', deploy_path: name, files } });
const depText = dep.result.content.map(p => p.text).join('\n');
const path = (depText.match(/gno\.land\/r\/[\w/]+/) || [])[0];
console.log('deployed', path, dep.result.isError ? 'ERROR ' + depText.slice(0, 300) : '');
if (process.env.OPEN === '1') {
  const deadline = String(Math.floor(Date.now() / 1000) + 365 * 86400);
  const o = await req('tools/call', { name: 'gno_call', arguments: { profile: 'local', realm: path, func: 'Open', args: ['bench', 'Bench event', '', deadline] } });
  console.log('Open gas', o.result.isError ? 'ERROR ' + o.result.content[0].text.slice(0, 300) : (o.result.structuredContent || {}).gas_used);
}
const gas = [];
for (let i = 0; i < Number(nStr); i++) {
  const h = String(i).padStart(64, '0');
  const r = await req('tools/call', { name: 'gno_call', arguments: { profile: 'local', realm: path, func: 'Record', args: ['bench', 'file ' + i, h, ''] } });
  const s = r.result.structuredContent || {};
  if (r.result.isError) { console.log('ERR', r.result.content[0].text.slice(0, 300)); break; }
  gas.push(s.gas_used);
}
console.log(name, 'gas per call:', gas.join(' '));
c.kill(); process.exit(0);
