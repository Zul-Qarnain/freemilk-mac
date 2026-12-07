#!/usr/bin/env bash
# Verify a running web-desktop session from Linux: health, live frame, and input.
set -uo pipefail

RUN="${1:?usage: verify-webdesktop.sh <run-id>}"
REPO="${FREEMILK_REPO:-Zul-Qarnain/freemilk-mac}"
OUT="/tmp/opencode/fmweb-$RUN"

rm -rf "$OUT"
for i in $(seq 1 60); do
  if gh run download -R "$REPO" "$RUN" -n freemilk-webdesktop -D "$OUT" >/dev/null 2>&1; then
    [ -s "$OUT/tunnel-url.txt" ] && break
  fi
  sleep 10
done

URL=$(cat "$OUT/tunnel-url.txt" 2>/dev/null)
echo "url: ${URL:-<none>}"
echo "--- trusted ---"; cat "$OUT/trusted-after.txt" 2>/dev/null | head -5
echo "--- health ---"; cat "$OUT/health.json" 2>/dev/null; echo
echo "--- bridge log ---"; tail -12 "$OUT/bridge-tail.txt" 2>/dev/null

[ -z "$URL" ] && { echo "no tunnel"; exit 1; }

TOKEN=$(cat "$OUT/token.txt" 2>/dev/null)
[ -z "$TOKEN" ] && TOKEN=$(curl -fsS --max-time 30 "$URL/" | grep -o 'const TOKEN = "[^"]*"' | sed 's/.*"\([^"]*\)"/\1/')
echo "token: ${TOKEN:-<none>}"
echo "--- live health ---"
curl -fsS --max-time 25 "$URL/health" || echo "health failed"
echo
echo "--- frame ---"
curl -fsS --max-time 30 "$URL/stream" -o "$OUT/live.jpg" --max-time 6 || true
ls -la "$OUT/live.jpg" 2>/dev/null
file "$OUT/live.jpg" 2>/dev/null
