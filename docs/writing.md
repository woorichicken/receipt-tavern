# How the page and the realm talk

These rules cover every sentence a person reads: the web page, the gnoweb pages the realm renders, the README and the demo video captions.

## Rules

1. **Answer first.** The result line says what happened in a few words (`✓ Match`, `No receipt carries this file`). The explanation comes on the next line.
2. **Say what a receipt proves, and what it does not.** It proves the filer knew the file by that block. It never proves the file was accepted, that a note is true, or that the person who opened an event is the organizer.
3. **Mark other people's words.** Notes and opener notes are always labelled *self-declared*. The page never repeats them as facts.
4. **Errors say what happened and what to do next.** No raw browser messages such as `Failed to fetch`. Example: "The Onyx testnet did not answer. Try again in a minute. Your file stayed on this device."
5. **Short sentences, plain verbs.** No "seamless", "leverage", "revolutionary" or "trustless" claims, and no numbers we have not measured.
6. **Gno words stay when they are the real names.** `realm`, `block`, `SHA-256` and `gnoweb` are what Gno developers call these things. We do not swap them for vaguer words.
7. **Times are block time in UTC**, written `2026-12-18 01:00 UTC`.

## Checked with

`copy-lint` over `web/index.html` and `README.md`, 2026-12-03 (after v6 and the submission-3 page changes): 0 errors. The 23 warnings left are Gno names (`realm`), the ✅ / ⏰ / ❌ marks that the README quotes from the realm's own pages, and bold on the deadline lines, so we kept them on purpose.
