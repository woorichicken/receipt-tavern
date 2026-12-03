#!/usr/bin/env bash
# End-to-end check of web/index.html against the live realm on Onyx, in a headless browser.
# usage: scripts/e2e.sh <a file that has a receipt> <its receipt number> [deadline chip text, e.g. "Before close"]
#        OTHER_ID=<a receipt for a different file> adds the "matches another receipt" check.
# Needs agent-browser and python3. Reads the chain only; it never writes to it.
set -u
FILE="${1:?file with a receipt}"
ID="${2:?receipt number}"
CHIP="${3:-No deadline on this event}" # the chip the receipt's event should show
PORT="${PORT:-8765}"
SHOTS="${SHOTS:-/tmp/receipt-tavern-e2e}"
export AGENT_BROWSER_SESSION="${AGENT_BROWSER_SESSION:-receipt-tavern-e2e}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$SHOTS"

# A copy with one byte changed must not match.
CHANGED="$SHOTS/changed-$(basename "$FILE")"
cp "$FILE" "$CHANGED" && printf 'x' >> "$CHANGED"
EMPTY="$SHOTS/empty.txt"; : > "$EMPTY"

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT/web" >/dev/null 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null; agent-browser close >/dev/null 2>&1' EXIT
sleep 1

PASS=0; FAIL=0
# innerText follows CSS text-transform (the deadline chips are upper case), so compare in lower case.
status_text() { agent-browser eval "document.getElementById('status').innerText.toLowerCase()" 2>/dev/null; }

# wait_for <name> <text the result must contain>
wait_for() {
  local name="$1" want got=""
  want="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"
  for _ in $(seq 1 20); do
    got="$(status_text)"
    case "$got" in *"$want"*) break ;; esac
    sleep 0.5
  done
  agent-browser screenshot "$SHOTS/$name.png" >/dev/null
  case "$got" in
    *"$want"*) PASS=$((PASS + 1)); echo "ok   $name" ;;
    *) FAIL=$((FAIL + 1)); echo "FAIL $name — wanted «${want}», got: $(printf '%s' "$got" | head -c 200)" ;;
  esac
}

# check <name> <receipt box value> <file> <text the result must contain>
check() {
  agent-browser open "http://127.0.0.1:$PORT/" >/dev/null
  agent-browser eval "document.getElementById('rid').value='$2'" >/dev/null
  [ -n "${OFFLINE:-}" ] && agent-browser eval "window.fetch=()=>Promise.reject(new Error('offline'))" >/dev/null
  agent-browser upload '#file' "$3" >/dev/null
  wait_for "$1" "$4"
}

# Type into the receipt field the way a person does, so the page's input listener fires.
type_rid() {
  agent-browser eval "(()=>{const r=document.getElementById('rid');r.focus();r.value='$1';r.dispatchEvent(new Event('input'));})()" >/dev/null
}

# assert_js <name> <JS expression that must be true>
assert_js() {
  local got; got="$(agent-browser eval "$2" 2>/dev/null)"
  case "$got" in *true*) PASS=$((PASS + 1)); echo "ok   $1" ;; *) FAIL=$((FAIL + 1)); echo "FAIL $1 ($got)" ;; esac
}

agent-browser set viewport 1440 900 >/dev/null || { echo "FAIL could not set 1440 width"; exit 1; }
check found          ""     "$FILE"    "for this file"
# Every card under a green "found" verdict is this file's receipt: none may be greyed as another file's.
assert_js found-cards-not-greyed "document.querySelectorAll('.receipt').length > 0 && !document.querySelector('.receipt.other')"
check deadline-chip  "$ID"  "$FILE"    "$CHIP"
check match-by-id    "$ID"  "$FILE"    "Match: this is the file on receipt #$ID"
check one-byte       "$ID"  "$CHANGED" "This is not the file on receipt #$ID"
# Under a red verdict the card is another file's receipt: it says so and its pass/late stamp is greyed.
assert_js mismatch-card-greyed "!!document.querySelector('.receipt.other') && getComputedStyle(document.querySelector('.receipt.other .chip')).fontWeight === '400' && document.querySelector('.receipt.other h2').innerText.includes('holds a different file')"
check no-receipt     ""     "$CHANGED" "probably not the file that was sent"
assert_js no-receipt-readme-link "!!document.querySelector('.next a[href*=\"github.com/woorichicken/receipt-tavern\"]')"
# A number typed before any file is chosen gets an answer, not silence.
agent-browser open "http://127.0.0.1:$PORT/" >/dev/null
type_rid "$ID"
wait_for number-without-file "Now choose the file"
check hash-sign-id   "#$ID" "$FILE"    "Match: this is the file on receipt #$ID"
check not-a-number   "abc"  "$FILE"    "is not a receipt number"
check empty-file     ""     "$EMPTY"   "is empty"
check full-width     "$(python3 -c "import sys;print(''.join(chr(0xFF10+int(c)) for c in sys.argv[1]))" "$ID")" "$FILE" "Match: this is the file on receipt #$ID"
check too-long       "1234567890" "$FILE" "at most 9 digits"
if [ -n "${OTHER_ID:-}" ]; then
  check other-receipt "$OTHER_ID" "$FILE" "This file matches receipt"
  # The button under that verdict jumps to the receipt that does match.
  agent-browser click '.verdict .goto' >/dev/null
  wait_for other-receipt-button "Match: this is the file on receipt #$ID"
fi
# Changing the number re-checks the file already chosen, with no new upload.
check number-change  "999999" "$FILE"  "Receipt #999999 does not exist"
type_rid "$ID"
wait_for number-change-rechecked "Match: this is the file on receipt #$ID"
# Choosing the same file again checks it again.
agent-browser eval "document.getElementById('status').replaceChildren()" >/dev/null
agent-browser upload '#file' "$FILE" >/dev/null
wait_for same-file-again "Match: this is the file on receipt #$ID"
check missing-id     "999999" "$FILE"  "Receipt #999999 does not exist"
# A wrong number still says which receipts the file is on.
wait_for missing-id-points-on "This file is on receipt"
OFFLINE=1 check rpc-down "" "$FILE"    "did not answer. Try again in a minute"

agent-browser set viewport 390 844 >/dev/null || { echo "FAIL could not set 390 width"; exit 1; }
check phone-found    ""     "$FILE"    "for this file"
# On a phone the number field is far below the verdict: typing a number must bring the new verdict on screen.
agent-browser eval "window.scrollTo(0, document.body.scrollHeight)" >/dev/null
type_rid "999999"
wait_for phone-number-typed "Receipt #999999 does not exist"
TOP="$(agent-browser eval "Math.round(document.querySelector('.verdict').getBoundingClientRect().top)")"
case "$TOP" in -*) FAIL=$((FAIL + 1)); echo "FAIL phone-verdict-in-view (top $TOP)" ;; *) PASS=$((PASS + 1)); echo "ok   phone-verdict-in-view (top $TOP)" ;; esac
# ...and the field being typed in stays on screen too, also when a long result (a receipt card) comes back.
type_rid "$ID"
wait_for phone-number-typed-match "Match: this is the file on receipt #$ID"
assert_js phone-field-in-view "(()=>{const b=document.getElementById('rid').getBoundingClientRect();return b.top>=0&&b.bottom<=innerHeight})()"
# The checks above really ran at phone width, and the page does not scroll sideways there.
W="$(agent-browser eval 'window.innerWidth')"
case "$W" in *390*) PASS=$((PASS + 1)); echo "ok   phone-width ($W)" ;; *) FAIL=$((FAIL + 1)); echo "FAIL phone-width ($W)" ;; esac
WIDE="$(agent-browser eval 'document.documentElement.scrollWidth > window.innerWidth')"
case "$WIDE" in *false*) PASS=$((PASS + 1)); echo "ok   phone-no-sideways-scroll" ;; *) FAIL=$((FAIL + 1)); echo "FAIL phone-no-sideways-scroll ($WIDE)" ;; esac

echo "passed $PASS · failed $FAIL · screenshots in $SHOTS"
[ "$FAIL" -eq 0 ]
