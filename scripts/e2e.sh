#!/usr/bin/env bash
# End-to-end check of web/index.html against the live realm on Onyx, in a headless browser.
# usage: scripts/e2e.sh <a file that has a receipt> <its receipt number> [deadline chip text, e.g. "Before close"]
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

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT/web" >/dev/null 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null; agent-browser close >/dev/null 2>&1' EXIT
sleep 1

PASS=0; FAIL=0
status_text() { agent-browser eval "document.getElementById('status').innerText" 2>/dev/null; }

# check <name> <receipt box value> <file> <text the result must contain>
check() {
  local name="$1" rid="$2" file="$3" want="$4" got=""
  agent-browser open "http://127.0.0.1:$PORT/" >/dev/null
  agent-browser eval "document.getElementById('rid').value='$rid'" >/dev/null
  [ -n "${OFFLINE:-}" ] && agent-browser eval "window.fetch=()=>Promise.reject(new Error('offline'))" >/dev/null
  agent-browser upload '#file' "$file" >/dev/null
  for _ in $(seq 1 20); do
    got="$(status_text)"
    case "$got" in *"$want"*) break ;; esac
    sleep 0.5
  done
  agent-browser screenshot "$SHOTS/$name.png" >/dev/null
  case "$got" in
    *"$want"*) PASS=$((PASS + 1)); echo "ok   $name" ;;
    *) FAIL=$((FAIL + 1)); echo "FAIL $name — wanted «$want», got: $(printf '%s' "$got" | head -c 200)" ;;
  esac
}

agent-browser set viewport 1440 900 >/dev/null || { echo "FAIL could not set 1440 width"; exit 1; }
check found          ""     "$FILE"    "for this file"
check deadline-chip  "$ID"  "$FILE"    "$CHIP"
check match-by-id    "$ID"  "$FILE"    "Match: this is the file on receipt #$ID"
check one-byte       "$ID"  "$CHANGED" "No match with receipt #$ID"
check no-receipt     ""     "$CHANGED" "No receipt carries this file"
check missing-id     "999999" "$FILE"  "Receipt #999999 does not exist"
OFFLINE=1 check rpc-down "" "$FILE"    "did not answer. Try again in a minute"

agent-browser set viewport 390 844 >/dev/null || { echo "FAIL could not set 390 width"; exit 1; }
check phone-found    ""     "$FILE"    "for this file"
# The checks above really ran at phone width, and the page does not scroll sideways there.
W="$(agent-browser eval 'window.innerWidth')"
case "$W" in *390*) PASS=$((PASS + 1)); echo "ok   phone-width ($W)" ;; *) FAIL=$((FAIL + 1)); echo "FAIL phone-width ($W)" ;; esac
WIDE="$(agent-browser eval 'document.documentElement.scrollWidth > window.innerWidth')"
case "$WIDE" in *false*) PASS=$((PASS + 1)); echo "ok   phone-no-sideways-scroll" ;; *) FAIL=$((FAIL + 1)); echo "FAIL phone-no-sideways-scroll ($WIDE)" ;; esac

echo "passed $PASS · failed $FAIL · screenshots in $SHOTS"
[ "$FAIL" -eq 0 ]
