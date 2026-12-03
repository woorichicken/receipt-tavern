# Receipt Tavern

**Public receipts for the files you send.** An AI agent records a file's SHA-256 on Gno.land through [gnomcp](https://github.com/gnoverse/gno-mcp). Anyone who holds the same file can hash it again and check it against the receipt on gnoweb. The file itself never goes on chain.

- Realm (Onyx testnet `onyx-1`): `gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v3`
- Live page: https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v3

## Why

Hackathons and contests run on "who sent what, and when". Ties go to the earlier entry, and files must not change after the deadline. Yet an entrant has no public way to show which exact file they sent. The confirmation e-mail lives in one inbox, and the hash lives in a private notes file.

Receipt Tavern puts that hash in a public, append-only realm. One link shows the receipt, and a second link shows whether a given file matches it.

## What a receipt proves, and what it does not

| A receipt proves | A receipt does not prove |
|---|---|
| The filer's address knew this exact SHA-256 **no later than** the block it was recorded in | That the event received or accepted the file |
| The receipt has not changed since then (no edit or delete function exists, not even for the deployer) | Anything written in the note; the page labels notes as *self-declared* |

## Use it

### 1. Check a file (no wallet needed)

```bash
shasum -a 256 my-entry.pdf          # or sha256sum
```

Then open `…/receipts/v3:h/<hash>` on gnoweb. It lists every receipt that carries this hash, oldest first. To compare against one receipt, open `…/receipts/v3:v/<id>/<hash>`, which shows ✅ Match or ❌ No match.

Or open `web/index.html` in a browser and drop the file on it. The page hashes the file locally, sends only the hash to the public RPC, and draws each matching receipt.

The same check from a terminal, read-only over the public RPC:

```bash
node scripts/check.mjs my-entry.pdf        # which receipts carry this file?
node scripts/check.mjs my-entry.pdf 1      # does receipt #1 match it?
```

### 2. Record a file with an AI agent (gnomcp)

Register gnomcp with your agent (Claude Code shown), then ask in plain words:

```bash
go install github.com/gnoverse/gno-mcp/cmd/gnomcp@v0.13.1
claude mcp add gnomcp -- "$(go env GOPATH)/bin/gnomcp"
```

> "Hash `one-bar-recipe.pdf` and record it on Receipt Tavern under event `artefact-ai-film-festival-3`."

The agent hashes the file locally, then calls `gno_call` → `Record(event, title, sha256, note)` with its own testnet key (`gno_key_generate` + `gno_faucet_fund`). gnomcp starts on its `local` profile, so tell the agent to use the `testnet` profile. gnomcp keeps the key out of the model and logs every write to its audit file.

Without an agent, the same call works from gnokey:

```bash
gnokey maketx call -pkgpath gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v3 \
  -func Record -args "<event>" -args "<title>" -args "<sha256>" -args "<note>" \
  -gas-fee 60000ugnot -gas-wanted 30000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <your-key>
```

## Realm API

| Function | What it does |
|---|---|
| `Record(cur realm, event, title, sha256Hex, note string) int` | Stores a receipt and returns its ID. The filer is the signer (`cur.Previous()`), never an argument. Height and time come from the block. |
| `Verify(id int, sha256Hex string) bool` | Exact match, case-insensitive. Never panics. |
| `IDsForHash(sha256Hex string) string` | Comma-separated receipt IDs for a hash, oldest first. |
| `Get(id int) (...)` · `Count() int` | Read one receipt / how many exist. |

Input rules: `event` is a slug (`a-z`, `0-9`, inner `-`, max 48). `title` is 1–100 bytes and `note` is 0–200 bytes, with no control characters or line breaks. `sha256` must be the full 64 hex characters, not a prefix. The same filer cannot record the same hash twice under one event. Other realms may call `Record`; the page then shows the calling realm as well.

Render routes: `""` home · `r/<id>` receipt · `v/<id>/<hash>` match check · `h/<hash>` receipts for a hash · `e/<event>` · `a/<address>`. Filer-written text is escaped, so a title cannot inject links, HTML or table breaks. Lists are capped so every page stays under gnomcp's ~4 KB render limit.

## Live demo data

These receipts are real, not seeded. They hold the hashes of three files our team sent to the Artefact AI Film Festival (film *One Bar*) on 2026-11-29. That submission time is the filer's own claim, so the note says *self-declared*. The receipts were recorded on 2026-12-03 by a gnomcp agent key.

| # | File | SHA-256 | Block |
|---|---|---|---|
| 1 | One Bar - synopsis.txt | `f1f6ae15…4d81ed` | 1590133 |
| 2 | One Bar - production journal (PDF) | `b1dd4cf6…559d1fd` | 1590134 |
| 3 | One Bar - recipe (PDF) | `7103f259…a905430b` | 1590135 |

## Develop

```bash
cd realm/receipts
gno test -v .      # record, duplicate rules, bad input, every Render route, page size
gno lint .
```

Deploy (package paths are immutable on Gno.land, so a new version goes to a new path, e.g. `receipts/v4`):

```bash
gnokey maketx addpkg -pkgpath gno.land/r/<your-g1>/receipts/v3 -pkgdir realm/receipts \
  -gas-fee 140000ugnot -gas-wanted 70000000 -max-deposit 10000000ugnot \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <key>
```

On Onyx, a new package is parked until the package checks pass. Each of our deploys was enabled automatically within a minute (v3: 27 seconds after block 1590115).

v1 and v2 are still on chain with their own demo receipts. v3 is the live version: [docs/gas.md](docs/gas.md) shows why the storage layout changed, with gas measured per Record.

`scripts/mcp-call.mjs` is a tiny MCP stdio client. It calls the same gnomcp tools from a script, which is how the demo receipts above were written.

## Not affiliated

Receipt Tavern is an independent project built for the Gnome Tavern hackathon. It is not run or endorsed by Gno.land.

## License

Apache-2.0
