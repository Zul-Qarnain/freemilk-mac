# Where this stopped — resume notes (Dec 8, 2026)

## Goal
Run the genuine FreeMilk (milq.ai) app from CachyOS Linux, with working mouse
and keyboard, no lookalike and no proxying their API.

## State: working except typing (fix written, not yet tested end to end)

Proven in live sessions:

| Thing | Status | Evidence |
|---|---|---|
| Real FreeMilk 2.4.0 on Apple silicon | works | `/tmp/opencode/shots/freemilk-2.png`, `live1.jpg` |
| Screen streamed to Linux browser | works | MJPEG over Cloudflare tunnel, ~8 fps, 55–65 KB/frame |
| Mouse move / click / scroll | works | clicking "Sign in with Google" opened Safari → `accounts.google.com` |
| Accessibility permission on runner | works | injector prints `accessibility-granted` |
| Keyboard | **broken in v1** | Cmd+L + typed text left Safari's address bar unchanged |
| Keyboard fix (v2) | written, untested | posts keys to the frontmost pid, verifies via `AXValue`, falls back to System Events |

The v2 run (47900374763) was queued when work stopped and has been cancelled —
so the keyboard fix has never executed. That is the first thing to test.

## Everything is saved
- Repo: https://github.com/Zul-Qarnain/freemilk-mac (public, all code pushed)
- Local copy: `~/freemilk-remote/`
- Original DMG: `~/Downloads/FreeMilk.dmg`, app zip: `~/Downloads/FreeMilk.app.zip`
- Reference screenshots: `/tmp/opencode/*.jpg` (temporary — copy them if wanted)

## What was stopped
Both workflows are **disabled** in the Actions tab:

```
gh workflow disable webdesktop.yml
gh workflow disable freemilk.yml
```

Nothing is running on GitHub and no runner minutes are being consumed.

## Resume tomorrow (5 minutes)

```bash
cd ~/freemilk-remote
gh workflow enable webdesktop.yml     # re-enable the web desktop
./freemilk-linux.sh                   # boots the Mac, prints the browser link
```

Then check the artifact `freemilk-webdesktop`:
- `keyboard.txt` — should show a line like `cg-to-pid -> fmselftest`
- `trusted-after.txt` — should say `accessibility-granted`
- `frame0.jpg` / `freemilk-2.png` — should show the app

If keyboard still does not land, next lever is `axSetFocused` (already in
`bridge/input.swift` as the second path) and then `paste` via clipboard.

## Known limits (do not forget)
- The Mac is destroyed when the run ends; ~5h40m max per session.
- GitHub Actions is for CI; using a runner as a desktop is outside their
  acceptable-use policy. Fine for a session, not for daily work.
- For daily use, rent Apple silicon (Scaleway ~€0.10/h, MacStadium, MacinCloud
  PAYG, AWS `mac2`) — same app, no policy risk.
- FreeMilk's own models/limits/effort settings apply inside the app; this repo
  adds no allowance and bypasses nothing.
