# Real FreeMilk on Linux

The genuine FreeMilk Mac app (2.4.0, build 1179) running on real Apple silicon,
streamed into a browser on CachyOS — mouse, wheel and keyboard included.

```
./freemilk-linux.sh
```

## Why it is done this way

FreeMilk ships **only** as a thin **arm64** Mach-O requiring **macOS 26**. Every
build on their Sparkle feed (2.2.0 → 2.4.0) is arm64-only, so the app cannot
execute on x86_64 Linux by any emulation route (Darling implements the x86_64
ABI; QEMU cannot boot Apple Silicon firmware; Rosetta only translates the other
way). Their API (`api.milq.ai`) also refuses non-app clients with
`403 This client is not supported` — the gate is Apple DeviceCheck / App Attest,
not a header, so a hand-written Linux client cannot authenticate.

That leaves one honest option: run the real app on real Apple silicon and stream
its screen. GitHub's free `macos-26` runners are Apple silicon (VirtualMac2,1)
with SIP disabled, which is enough.

## What a session does

1. Boots a `macos-26` runner and installs the official DMG.
2. Compiles a tiny Swift input injector and grants it Accessibility + Screen
   Recording by writing the runner's TCC database (possible because SIP is off).
3. Launches FreeMilk and starts `bridge/server.py`, which streams the screen as
   MJPEG and forwards pointer/keyboard events into CoreGraphics.
4. Opens a Cloudflare quick tunnel to that bridge.
5. Prints the URL in the step summary and keeps the Mac alive for up to ~5h40m.

No VNC, no ARD/DH handshake, no third-party client.

## Files

| Path | Purpose |
|---|---|
| `.github/workflows/webdesktop.yml` | The runner job that boots the Mac and the bridge |
| `bridge/server.py` | MJPEG stream + HTTP input endpoint |
| `bridge/ui.html` | Browser desktop (letterbox-aware pointer mapping, key batching) |
| `bridge/input.swift` | CoreGraphics injector: pid-targeted keys, AX verification, clipboard paste |
| `bridge/grant_tcc.sh` | Writes Accessibility / Screen Recording grants |
| `bridge/keyboard_selftest.sh` | Proves which typing path works on that runner |
| `freemilk-linux.sh` | One command: dispatch a run, wait, open the desktop |

## Verified so far

- FreeMilk 2.4.0 renders on the runner (screenshot + live stream).
- Clicking "Sign in with Google" inside the streamed window opens Safari on
  `accounts.google.com` — pointer injection works end to end.
- Accessibility grant reports `accessibility-granted` for the injector.
- Keyboard events posted to the HID tap are dropped inside the VM; the bridge
  therefore posts to the frontmost app's pid, verifies the text through the
  accessibility API, and falls back to System Events if the field did not change.

## Caveats

- **Ephemeral.** The Mac is destroyed when the run ends. Sign in with Google,
  and keep projects in FreeMilk Drive or your GitHub account.
- **Policy.** GitHub Actions is meant for CI. Using a runner as an interactive
  desktop is outside their acceptable use policy; do not make this your daily
  driver. For that, rent an Apple-silicon Mac (Scaleway ~€0.10/h, MacStadium,
  MacinCloud PAYG, AWS `mac2`) and connect with Remmina/`vncviewer`.
- **Allowance.** You still use your own FreeMilk account; the free models and
  limits are theirs, not something this repo bypasses.
