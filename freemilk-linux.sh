#!/usr/bin/env bash
# Start the genuine FreeMilk Mac app on GitHub's arm64 macOS runner and open it
# in your Linux browser through noVNC.
set -euo pipefail

REPO="${FREEMILK_REPO:-Zul-Qarnain/freemilk-mac}"
WF="freemilk.yml"

if ! gh auth status >/dev/null 2>&1; then
  echo "gh is not logged in. Run: gh auth login" >&2
  exit 1
fi

echo "Starting a macOS 26 (Apple silicon) runner…"
before=$(gh run list -R "$REPO" -w "$WF" -L 1 --json databaseId --jq '.[0].databaseId' 2>/dev/null || echo 0)
gh workflow run -R "$REPO" "$WF" -f minutes=120
sleep 6
run=$(gh run list -R "$REPO" -w "$WF" -L 1 --json databaseId --jq '.[0].databaseId')
echo "Run: https://github.com/$REPO/actions/runs/$run"

echo "Waiting for the Mac to boot and FreeMilk to launch (usually 3–5 min)…"
url=""
for i in $(seq 1 90); do
  rm -rf /tmp/freemilk-art
  if gh run download -R "$REPO" "$run" -n freemilk-screenshots -D /tmp/freemilk-art >/dev/null 2>&1; then
    if [ -s /tmp/freemilk-art/tunnel-url.txt ]; then
      url=$(head -1 /tmp/freemilk-art/tunnel-url.txt)
      break
    fi
  fi
  sleep 10
done

if [ -z "$url" ]; then
  echo "Timed out. Open the run page above and read the step summary." >&2
  exit 1
fi

link="$url/vnc.html?autoconnect=1&resize=remote&password=milkshake1"
echo
echo "FreeMilk is live:"
echo "  $link"
echo
echo "Password (if asked): milkshake1"
echo "Stop the session from the run page when done."
echo

if command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$link" >/dev/null 2>&1 || true
fi
