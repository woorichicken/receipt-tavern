#!/usr/bin/env node
// Check a local file against Receipt Tavern on Gno.land — read-only, no key needed.
//
//   node scripts/check.mjs <file>            # which receipts carry this file's hash?
//   node scripts/check.mjs <file> <id>       # does receipt <id> match this file?
//
// It hashes the file locally (the file never leaves your machine) and asks the
// realm through the public RPC: IDsForHash / Verify via vm/qeval.
// Exit code: 0 match found · 1 no match · 64 usage error.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

const RPC = process.env.RECEIPTS_RPC || 'https://rpc.onyx.testnets.gno.land:443';
const REALM = process.env.RECEIPTS_REALM || 'gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v1';
const GNOWEB = process.env.RECEIPTS_GNOWEB || 'https://onyx.testnets.gno.land';

const [file, idArg] = process.argv.slice(2);
if (!file || (idArg && !/^\d+$/.test(idArg))) {
  console.error('usage: check.mjs <file> [receipt-id]');
  process.exit(64);
}

const hash = createHash('sha256').update(readFileSync(file)).digest('hex');

async function qeval(expr) {
  const data = Buffer.from(`${REALM}.${expr}`).toString('hex');
  const url = `${RPC}/abci_query?path=${encodeURIComponent('"vm/qeval"')}&data=0x${data}`;
  const body = await (await fetch(url)).json();
  const res = body.result.response.ResponseBase;
  if (res.Error) throw new Error(`qeval ${expr}: ${JSON.stringify(res.Error)}`);
  return Buffer.from(res.Data, 'base64').toString(); // e.g. ("1,2" string) or (true bool)
}

const webBase = `${GNOWEB}/${REALM.replace(/^gno\.land\//, '')}`;
console.log(`file    ${file}`);
console.log(`sha256  ${hash}`);

if (idArg) {
  const out = await qeval(`Verify(${idArg}, "${hash}")`);
  const match = out.startsWith('(true');
  console.log(match ? `✅ match — receipt #${idArg}` : `❌ no match — receipt #${idArg} holds a different hash`);
  console.log(`page    ${webBase}:v/${idArg}/${hash}`);
  process.exit(match ? 0 : 1);
}

const out = await qeval(`IDsForHash("${hash}")`);
const ids = (out.match(/^\("([^"]*)"/) || [])[1] || '';
if (ids) {
  console.log(`✅ receipts: ${ids.split(',').map((id) => '#' + id).join(' ')}`);
} else {
  console.log('❌ no receipt carries this hash');
}
console.log(`page    ${webBase}:h/${hash}`);
process.exit(ids ? 0 : 1);
