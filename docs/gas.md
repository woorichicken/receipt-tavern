# Gas per Record — why the storage layout changed twice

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
