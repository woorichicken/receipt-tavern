# Receipt Tavern

**Public receipts for the files you send.** An AI agent records a file's SHA-256 on Gno.land through [gnomcp](https://github.com/gnoverse/gno-mcp). Anyone who holds the same file can hash it again and check it against the receipt on gnoweb. The file itself never goes on chain. An event can carry a fixed deadline, and then every receipt also shows whether it was recorded before or after close.

- Realm (Onyx testnet `onyx-1`): `gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6`
- Live page: https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6
- Submission box that reads the verdict: `gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/submitbox/v2` ([page](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/submitbox/v2))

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

Then open `…/receipts/v6:h/<hash>` on gnoweb. It lists every receipt that carries this hash, oldest first. To compare against one receipt, open `…/receipts/v6:v/<id>/<hash>`, which shows ✅ Match or ❌ No match.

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
gnokey maketx call -pkgpath gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6 \
  -func Record -args "<event>" -args "<title>" -args "<sha256>" -args "<note>" \
  -gas-fee 60000ugnot -gas-wanted 30000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <your-key>
```

### 3. Give an event a deadline

```bash
gnokey maketx call -pkgpath gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6 \
  -func Open -args "<event>" -args "<title>" -args "<note>" -args "<deadline, unix seconds>" \
  -gas-fee 30000ugnot -gas-wanted 15000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <your-key>
```

`Open` works only before the event's first receipt, and only once. Nobody can move the deadline later, the opener included. From then on each receipt under the event shows **✅ Before close** or **⏰ After close, 3h 12m late**, and the event page counts both. Anyone can open an event name first, so the event page always starts with the opener's address and asks you to check that the organizer published it.

We opened `gnome-tavern-hackathon-2026` ourselves, as participants, with the deadline from the hackathon's public rules (December 18, 01:00 UTC). Its page and its note say that we are not the organizer. When we submit, our agent records the hash of our own submission bundle under that event, so it shows up there: [`:e/gnome-tavern-hackathon-2026`](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6:e/gnome-tavern-hackathon-2026). The bundle is `git archive` of a tagged commit of this repository; see [Check our own submission](#check-our-own-submission).

The late demo event: to show ⏰ After close with a real file, we also opened [`receipt-tavern-late-demo`](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6:e/receipt-tavern-late-demo). **It is for the demo only. We set its deadline ourselves (2026-12-03 11:00 UTC), and it is not a real hackathon deadline.** Its page says the same. After that deadline our agent records the same submission bundle there, so the one file has a ✅ receipt under the hackathon event and a ⏰ receipt under the demo event.

### 4. Let another realm use the verdict: the submission box

`submitbox/v2` is a second realm that only reads `receipts/v6`. You hand it a receipt number, and it keeps it as your entry for that receipt's event:

```bash
gnokey maketx call -pkgpath gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/submitbox/v2 \
  -func Submit -args "<receipt #>" -gas-fee 30000ugnot -gas-wanted 15000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <your-key>
```

It takes the receipt only if you are its filer and `Status(id)` is `before-close`. A receipt recorded after close, or under an event with no deadline, is refused with a plain message. Submitting again replaces your earlier entry, so the box always holds one entry per filer per event. `:e/<event>` lists the entries. The box trusts the event's deadline exactly as far as the receipts realm does: it is the opener's deadline, not necessarily the organizer's.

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

These receipts are real, not seeded. They hold the hashes of three files our team sent to the Artefact AI Film Festival (film *One Bar*) on 2026-11-29. That submission time is the filer's own claim, so the page labels the note *self-declared*. A gnomcp agent key first recorded them on `receipts/v5` (#1 to #3) and recorded the same three files again on `receipts/v6` on 2026-12-03; each v6 note names its v5 receipt. That festival event has no deadline in the realm, because we are not its organizer and its deadline had passed. The receipts for our own submission bundle come after these; see [Check our own submission](#check-our-own-submission).

| # | File | SHA-256 | Block |
|---|---|---|---|
| 1 | One Bar - synopsis.txt | `f1f6ae15…4d81ed` | 1594178 |
| 2 | One Bar - production journal (PDF) | `b1dd4cf6…559d1fd` | 1594181 |
| 3 | One Bar - recipe (PDF) | `7103f259…a905430b` | 1594182 |

## Develop

```bash
cd realm
gno test -v ./receipts    # record, duplicate rules, bad input, deadlines, every Render route, absolute links, page size
gno test -v ./submitbox   # filer only, before close only, replace, refuse after close and no deadline
gno lint ./receipts ./submitbox
```

`realm/gnowork.toml` makes the two folders one workspace, so the submission box tests run against the local receipts code.

Deploy (package paths are immutable on Gno.land, so a new version goes to a new path, e.g. `receipts/v7`):

```bash
gnokey maketx addpkg -pkgpath gno.land/r/<your-g1>/receipts/v7 -pkgdir realm/receipts \
  -gas-fee 140000ugnot -gas-wanted 70000000 -max-deposit 10000000ugnot \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast <key>
```

On Onyx, a new package is parked until the package checks pass. Each of our deploys was enabled automatically within about a minute. For v5 (block 1592878), a call sent inside that minute failed with an internal error, and the same call worked when sent again.

v1 to v5 are still on chain with their own receipts. v6 is the live version. v5 started writing every link as an absolute path, because v4's links such as `(:r/3)` show as plain text on gnoweb; a test fails if any page has a relative link. v6 changes how lists read on a phone: one line per receipt instead of a table (a table's block column wrapped at 390 px), the verdict in words on each line (✅ before close / ⏰ after close), and the event name and hash prefix on each home-page line, so two receipts for the same file under different events can be told apart. A test checks that the same file under two events reads apart. [docs/gas.md](docs/gas.md) shows why the storage layout changed, and what a deadline adds to each Record (about 0.97M gas), measured per call.

`scripts/e2e.sh <file> <receipt #>` opens `web/index.html` in a headless browser against the live realm. It checks that every card under a green verdict is shown as this file's receipt, a match, a one-byte change (and that the card under that red verdict is greyed and says it holds a different file), a missing receipt and its README link, a number typed before any file, an unknown number (which still names the receipts that do carry the file), `#3` and non-numbers in the receipt field, an empty file, a re-check when the number changes, choosing the same file twice, an RPC failure, and at phone width that both the verdict and the field being typed in stay on screen. It only reads the chain. Set `OTHER_ID` to a receipt for a different file to also check the "this file matches receipt #N instead" message.

`scripts/mcp-call.mjs` is a tiny MCP stdio client. It calls the same gnomcp tools from a script, which is how the demo receipts above were written.

## Check our own submission

Our hackathon submission is the git tag `submission-3` of this repository. Its bundle is the tar that `git archive` makes from that tag, and a receipt under `gnome-tavern-hackathon-2026` on `receipts/v6` holds that tar's SHA-256:

```bash
git clone https://github.com/woorichicken/receipt-tavern && cd receipt-tavern
git archive --format=tar submission-3 | shasum -a 256
```

**History.** Earlier bundles keep their receipts on chain, unchanged:

- `submission-1`: receipts #4 and #5 on `receipts/v5`. Two reviews and a user test then found screen defects in it: block numbers that wrapped at phone width, a table header that broke, receipts #4 and #5 that looked alike on the home page, and a green stamp under a red "not this file" verdict. We fixed them in `receipts/v6`, `submitbox/v2` and the web page.
- `submission-2` (SHA-256 `84f4ca3e31c0dfcf8f9aee2c2c722a20bb152fe9463ae8f38acea3c9aa2db016`): receipts [#4](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6:r/4) and [#5](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6:r/5) on `receipts/v6`, blocks 1594279 and 1594562. Before we published it, we found a bug we had added to the web page: for a file with two receipts, the second card was greyed and labelled "holds a different file". `submission-3` fixes that one line, and the end-to-end check now fails if any card under a green verdict is greyed. The realms did not change.

The current bundle is `submission-3`.

The bundle's SHA-256 is `26e3802bf3bc9d71a7bcc22277cc8216660e5435c1f9d4f2a64efc8af4cb215c` (675,840 bytes). Our gnomcp agent recorded it twice on `receipts/v6`, on 2026-12-03:

| Receipt | Event | Verdict | Block |
|---|---|---|---|
| [#6](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6:r/6) | `gnome-tavern-hackathon-2026` (deadline 2026-12-18 01:00 UTC, from the public rules) | ✅ Before close | 1594671 |
| [#7](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/receipts/v6:r/7) | `receipt-tavern-late-demo` (demo only, deadline set by us, not a real hackathon deadline) | ⏰ After close, 16m late | 1594673 |

The same agent then handed both receipts to the submission box. It [kept #6](https://onyx.testnets.gno.land/r/g1fdh27vu0aak039krvuged7dgqxhpvua6rhhdqt/submitbox/v2:e/gnome-tavern-hackathon-2026), which replaces our earlier entry #4, and refused #7 with `receipt #7 was recorded after receipt-tavern-late-demo closed` (gnomcp stopped it at simulation, so no transaction was sent).

![The submission-3 bundle dropped on the web page: receipt #6 before close, receipt #7 after close](demo/submission-before-and-after.png)

The tag is the submission. Commits after it on `main` add the receipt numbers, links and screenshots of the recorded receipts, plus fixes to the test scripts; they are not part of the bundle. A file cannot hold its own hash, so the bundle's SHA-256 and its receipt numbers are added in the commit right after the tag. Any change to realm or web code goes into a new tag, recorded as a new receipt. The latest tag recorded before close is the one we stand behind. Hash the tag, not `main`: `main` has later README commits, so `git archive main` gives a different hash by design.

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
