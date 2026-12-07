#!/usr/bin/env bash
# Boot a real Apple-silicon Mac running the genuine FreeMilk app, then open its
# screen in your Linux browser (mouse + keyboard work).
set -euo pipefail

REPO="${FREEMILK_REPO:-Zul-Qarnain/freemilk-mac}"
WF="webdesktop.yml"
MINUTES="${FREEMILK_MINUTES:-150}"
ART="/tmp/freemilk-art"

if ! gh auth status >/dev/null 2>&1; then
  echo "gh is not logged in. Run: gh auth login" >&2
  exit 1
fi

echo "Requesting a macOS 26 (Apple silicon) runner for ${MINUTES}m…"
gh workflow run -R "$REPO" "$WF" -f "minutes=$MINUTES" >/dev/null
sleep 6
RUN=$(gh run list -R "$REPO" -w "$WF" -L 1 --json databaseId --jq '.[0].databaseId')
echo "Run: https://github.com/$REPO/actions/runs/$RUN"

echo "Waiting for the Mac to boot, install FreeMilk and open the tunnel…"
URL=""
for _ in $(seq 1 90); do
  rm -rf "$ART"
  if gh run download -R "$REPO" "$RUN" -n freemilk-webdesktop -D "$ART" >/dev/null 2>&1; then
    if [ -s "$ART/tunnel-url.txt" ]; then URL=$(cat "$ART/tunnel-url.txt"); break; fi
  fi
  sleep 10
done

if [ -z "$URL" ]; then
  echo "Timed out. Open the run page above; its summary has the link." >&2
  exit 1
fi

TOKEN=$(curl -fsS --max-time 30 "$URL/" | grep -o 'const TOKEN = "[^"]*"' | sed 's/.*"\([^"]*\)"/\1/')
LINK="$URL/?t=$TOKEN"

echo
echo "FreeMilk is live (genuine app, Apple silicon, macOS 26):"
echo "  $LINK"
echo
echo "Left click / right click / wheel / keyboard all reach the Mac."
echo "Sessions last up to ~5h40m; cancel the run in the Actions tab to stop it."

command -v xdg-open >/dev/null 2>&1 && xdg-open "$LINK" >/dev/null 2>&1 || true
