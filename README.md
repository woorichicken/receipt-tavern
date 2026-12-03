# Receipt Tavern

**Public receipts for the files you send.** An AI agent records a file's SHA-256 on Gno.land through [gnomcp](https://github.com/gnoverse/gno-mcp). Anyone who holds the same file can hash it again and check it against the receipt on gnoweb. The file itself never goes on chain. An event can carry a fixed deadline, and then every receipt also shows whether it was recorded before or after close.

- Realm (Onyx testnet `onyx-1`): `gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v4`
- Live page: https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v4

## Why

Hackathons and contests run on "who sent what, and when". Ties go to the earlier entry, and files must not change after the deadline. Yet an entrant has no public way to show which exact file they sent. The confirmation e-mail lives in one inbox, and the hash lives in a private notes file.

Receipt Tavern puts that hash in a public, append-only realm. One link shows the receipt, and a second link shows whether a given file matches it.

## What a receipt proves, and what it does not

| A receipt proves | A receipt does not prove |
|---|---|
| The filer's address knew this exact SHA-256 **no later than** the block it was recorded in | That the event received or accepted the file |
| The receipt has not changed since then (no edit or delete function exists, not even for the deployer) | Anything written in the note; the page labels notes as *self-declared* |
| For an event with a deadline: whether the receipt was recorded before or after close, by block time | That whoever opened the event is its organizer; the event page names the opener and says it cannot tell |

## Use it

### 1. Check a file (no wallet needed)

```bash
shasum -a 256 my-entry.pdf          # or sha256sum
```

Then open `…/receipts/v4:h/<hash>` on gnoweb. It lists every receipt that carries this hash, oldest first. To compare against one receipt, open `…/receipts/v4:v/<id>/<hash>`, which shows ✅ Match or ❌ No match.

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
gnokey maketx call -pkgpath gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v4 \
  -func Record -args "<event>" -args "<title>" -args "<sha256>" -args "<note>" \
  -gas-fee 60000ugnot -gas-wanted 30000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <your-key>
```

### 3. Give an event a deadline

```bash
gnokey maketx call -pkgpath gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v4 \
  -func Open -args "<event>" -args "<title>" -args "<note>" -args "<deadline, unix seconds>" \
  -gas-fee 30000ugnot -gas-wanted 15000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <your-key>
```

`Open` works only before the event's first receipt, and only once. Nobody can move the deadline later, the opener included. From then on each receipt under the event shows **✅ Before close** or **⏰ After close, 3h 12m late**, and the event page counts both. Anyone can open an event name first, so the event page always starts with the opener's address and asks you to check that the organizer published it.

We opened `gnome-tavern-hackathon-2026` ourselves, as participants, with the deadline from the hackathon's public rules (December 18, 01:00 UTC). Its page and its note say that we are not the organizer. When we submit, our agent records the hash of our own submission bundle under that event, so it shows up there: [`:e/gnome-tavern-hackathon-2026`](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v4:e/gnome-tavern-hackathon-2026). The bundle is `git archive` of a tagged commit of this repository; see [Check our own submission](#check-our-own-submission).

## Realm API

| Function | What it does |
|---|---|
| `Record(cur realm, event, title, sha256Hex, note string) int` | Stores a receipt and returns its ID. The filer is the signer (`cur.Previous()`), never an argument. Height and time come from the block. |
| `Verify(id int, sha256Hex string) bool` | Exact match, case-insensitive. Never panics. |
| `IDsForHash(sha256Hex string) string` | Comma-separated receipt IDs for a hash, oldest first. |
| `Get(id int) (...)` · `Count() int` | Read one receipt / how many exist. |
| `Open(cur realm, event, title, note string, deadlineUnix int64)` | Fixes a deadline for an event that has no receipts yet. Once only; the deadline must be in the future and within 5 years. |
| `Status(id int) string` | `before-close`, `after-close`, `no-deadline`, or `""` for an unknown id. Never panics, so other realms can gate on it. |
| `EventInfo(event string) (...)` | Title, note, opener, deadline, opening block, and how many receipts came before and after close. |

Input rules: `event` is a slug (`a-z`, `0-9`, inner `-`, max 48). `title` is 1–100 bytes and `note` is 0–200 bytes, with no control characters or line breaks. `sha256` must be the full 64 hex characters, not a prefix. The same filer cannot record the same hash twice under one event. Other realms may call `Record`; the page then shows the calling realm as well.

Render routes: `""` home · `r/<id>` receipt · `v/<id>/<hash>` match check · `h/<hash>` receipts for a hash · `e/<event>` · `a/<address>`. Filer-written text is escaped, so a title cannot inject links, HTML or table breaks. Lists are capped so every page stays under gnomcp's ~4 KB render limit.

## Live demo data

These receipts are real, not seeded. They hold the hashes of three files our team sent to the Artefact AI Film Festival (film *One Bar*) on 2026-11-29. That submission time is the filer's own claim, so the note says *self-declared*. The receipts were recorded on 2026-12-03 by a gnomcp agent key. That festival event has no deadline in the realm, because we are not its organizer and its deadline had passed.

| # | File | SHA-256 | Block |
|---|---|---|---|
| 1 | One Bar - synopsis.txt | `f1f6ae15…4d81ed` | 1592048 |
| 2 | One Bar - production journal (PDF) | `b1dd4cf6…559d1fd` | 1592049 |
| 3 | One Bar - recipe (PDF) | `7103f259…a905430b` | 1592050 |

## Develop

```bash
cd realm/receipts
gno test -v .      # record, duplicate rules, bad input, deadlines, every Render route, page size
gno lint .
```

Deploy (package paths are immutable on Gno.land, so a new version goes to a new path, e.g. `receipts/v5`):

```bash
gnokey maketx addpkg -pkgpath gno.land/r/<your-g1>/receipts/v4 -pkgdir realm/receipts \
  -gas-fee 140000ugnot -gas-wanted 70000000 -max-deposit 10000000ugnot \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <key>
```

On Onyx, a new package is parked until the package checks pass. Each of our deploys was enabled automatically within a minute (v4: 45 seconds after block 1592030).

v1, v2 and v3 are still on chain with their own demo receipts. v4 is the live version and the only one with deadlines. [docs/gas.md](docs/gas.md) shows why the storage layout changed, and what a deadline adds to each Record (about 0.97M gas), measured per call.

`scripts/e2e.sh <file> <receipt #>` opens `web/index.html` in a headless browser against the live realm and checks a match, a one-byte change, a missing receipt, an unknown number, an RPC failure and the phone width (it only reads the chain).

`scripts/mcp-call.mjs` is a tiny MCP stdio client. It calls the same gnomcp tools from a script, which is how the demo receipts above were written.

## Check our own submission

Our hackathon submission is the git tag `submission-1` of this repository. Its bundle is the tar that `git archive` makes from that tag, and the receipt under `gnome-tavern-hackathon-2026` holds that tar's SHA-256:

```bash
git clone <this repository> receipt-tavern && cd receipt-tavern
git archive --format=tar submission-1 | shasum -a 256
```

The tag is the submission. Commits after it on `main` only add the receipt number and links to this README; they are not part of the bundle.

Compare the result with the receipt on the event page, or write the tar to a file and drop it on `web/index.html`. Later commits do not change the tag, so the receipt stays checkable while we keep building.

## Limits

- **Event names are first come, first served, both ways.** Anyone can open a name before the organizer does, which is why the event page leads with the opener's address. And once anyone records a receipt under a name, that name can no longer be opened at all. An organizer who wants a deadline should open the event before announcing its name.
- **Block time, not wall-clock time.** "Before close" compares the block's timestamp with the deadline. A receipt sent seconds before the deadline can land in a later block.
- **A receipt is not an acceptance.** It shows the filer knew the file by that block. Only the organizer can say what they received.
- **Testnet.** Everything here runs on Onyx (`onyx-1`), a test network.

## How this differs from Sealbook

Sealbook, another entry in this hackathon, is a general notary realm: it records a file's fingerprint with the sealer's address and block height, and adds attestations that can be revoked. Receipt Tavern overlaps with it on the fingerprint part; we found it after building ours. Receipt Tavern narrows the job to submissions. Receipts are grouped by event with a file name, an event can carry a deadline that can never be moved, and each receipt says whether it came before or after it. Receipts are written by an AI agent through gnomcp, and a web page checks a dropped file against them without uploading it. If you need attestations or revocation, Sealbook covers that and Receipt Tavern does not.

## Not affiliated

Receipt Tavern is an independent project built for the Gnome Tavern hackathon. It is not run or endorsed by Gno.land.

## License

Apache-2.0
