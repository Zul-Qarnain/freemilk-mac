# FreeMilk on Linux (real app, remote Mac)

The genuine FreeMilk Mac app cannot execute on x86_64 Linux: every published
build (2.2.0 → 2.4.0) is a **thin arm64 Mach-O** requiring **macOS 26**, and
Darling only implements the x86_64 macOS ABI, so there is no emulation that can
load it. The only way to run the *real* app from a Linux desktop is to run it on
Apple silicon and stream its screen into a browser.

This repo does that for free on GitHub Actions' arm64 macOS 26 runners.

## What happens on a run

1. A `macos-26` (Apple silicon) runner boots.
2. The official DMG is downloaded from FreeMilk's own Sparkle feed, mounted and
   installed to `/Applications`, quarantine removed.
3. macOS screen sharing is switched on with a VNC password.
4. FreeMilk is launched and a screenshot is taken as proof.
5. `websockify` + `noVNC` serve the Mac's screen, and a Cloudflare quick tunnel
   exposes it over HTTPS.
6. The job stays alive for up to ~5h40m.

## Use it

1. Actions → **FreeMilk on a real Mac** → *Run workflow*.
2. Open the run, expand **Serve noVNC through Cloudflare**.
3. Copy the `https://….trycloudflare.com` line and open it in your browser.
4. Click **Connect**, password `milkshake1`.
5. Sign in to FreeMilk (Google) inside the remote screen and use it normally.

## Limits of this route

- Each run is a fresh Mac: projects live only in that session unless you back
  them up with FreeMilk Drive.
- GitHub-hosted jobs are capped at 6 hours and are meant for CI. Using them as
  an interactive desktop is outside GitHub's acceptable use policy and could get
  the account flagged. Use a paid Mac host for anything regular.
- macOS 26 + arm64 is mandatory, so the runner label must stay `macos-26`.

## Stable alternative (paid, ~€0.10–1/hour)

Same idea, real machine, no policy risk:

- Scaleway Apple silicon (M1 Mac mini), MacinCloud pay-as-you-go, MacStadium,
  or AWS EC2 `mac2`/`mac1` (24h minimum allocation).
- On the Mac: System Settings → General → Sharing → Screen Sharing, then reach
  it with `vncviewer`/Remmina from CachyOS, or tunnel it with
  `ssh -L 5900:localhost:5900 user@mac`.
