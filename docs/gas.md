# Gas per Record — why the storage layout changed twice, and what deadlines cost

Measured on a local `gnoland start -lazy` node (Gno v1.8.0), through gnomcp's `gno_call` with the built-in `test1` key. Every receipt shares **one event and one filer**, which is close to the worst case for the per-event and per-address indexes. Script: `scripts/bench-gas.mjs`.

| Receipt # | v1 slice + `[]int` lists | v2 flat avl index | v3 per-key buckets (live) |
|---:|---:|---:|---:|
| 1 | 7,108,877 | 8,439,378 | 8,433,122 |
| 5 | 10,947,743 | 17,922,414 | 14,363,276 |
| 10 | 14,142,034 | 23,267,584 | 18,562,352 |
| 18 | 16,564,173 | 26,968,856 | 20,824,549 |
| 25 | 17,637,027 | 27,945,531 | 20,828,032 |

- **v1** grows with every receipt (about +0.16M per receipt after the first few), because the receipt slice and the `[]int` id lists are re-saved whole. At a thousand receipts that is well over 150M gas per Record.
- **v2** moved everything into avl trees. Cost then only steps up when a tree gains a level (receipts 5, 10, 18 above), but each Record touched 8 tree paths, so the constant was high.
- **v3** gives each event, hash and address its own small bucket, and checks duplicates inside the hash's bucket. A Record now walks one big tree plus a few small ones: about 25% less than v2, and still logarithmic.

On Onyx the first three v1 receipts used 7.51M, 8.78M and 9.91M gas, the first three v2 receipts used 8.84M, 11.84M and 14.17M, and the first three v3 receipts used 8.84M, 10.89M and 12.20M. The local node reproduces the chain within about 5%.

## v4: event deadlines

v4 adds `Open(event, title, note, deadline)`. Measured the same way, on one node, in one run (`OPEN=1` opens the bench event first):

| Receipt # | v3 | v4, event never opened | v4, event opened |
|---:|---:|---:|---:|
| 1 | 8,434,062 | 8,850,067 | 9,401,152 |
| 5 | 14,364,393 | 14,780,438 | 15,331,890 |
| 10 | 18,563,509 | 18,979,497 | 19,530,949 |
| 18 | 20,825,706 | 21,242,034 | 21,793,741 |
| 25 | 20,829,180 | 21,245,157 | 21,796,609 |

- A Record costs about 0.42M more in v4 (the larger package), and about 0.97M more when its event has a deadline, because it also updates the event's before/after counters. The curve keeps the v3 shape.
- `Open` itself used 5.74M on the local node and 6.22M on Onyx.
- On Onyx the first three v4 receipts (event without a deadline) used 9.39M, 11.44M and 12.75M gas.

## v5: absolute links, and the submission box

v5 changes only how pages are written (absolute links, list layout). Measured on Onyx, 2026-12-03:

| Call | Gas used |
|---|---:|
| Deploy `receipts/v5` | 50,165,621 |
| Deploy `submitbox/v1` | 14,551,454 |
| `Open` gnome-tavern-hackathon-2026 | 6,240,036 |
| `Open` receipt-tavern-late-demo | 6,593,098 |
| `Record` #1, #2, #3 (event without a deadline, gnomcp agent key) | 9,524,720 · 11,580,010 · 12,886,200 |

The three Records cost 0.13M to 0.14M more than the same three on v4 (9.39M, 11.44M, 12.75M). The v5 package is larger; we have not measured whether that is the whole cause.

## v6: one line per receipt, and the submission box v2

v6 changes only how pages are written (one line per receipt instead of tables). `submitbox/v2` is `submitbox/v1` pointed at `receipts/v6`, with the same change to its list. Measured on Onyx, 2026-12-03:

| Call | Gas used |
|---|---:|
| Deploy `receipts/v6` | 52,821,781 |
| Deploy `submitbox/v2` | 14,622,966 |
| `Open` gnome-tavern-hackathon-2026 | 6,248,546 |
| `Open` receipt-tavern-late-demo | 6,601,608 |
| `Record` #1, #2, #3 (event without a deadline, gnomcp agent key) | 9,636,659 · 11,691,949 · 12,998,139 |

The three Records cost about 0.11M more than the same three on v5. The v6 package is larger again; as for v5, we have not measured whether that is the whole cause.
