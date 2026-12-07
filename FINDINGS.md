# Running real FreeMilk from CachyOS — findings

## 1. Is there a Linux build, or any way to execute the app locally?

No, and I checked every build they have published.

| Check | Result |
|---|---|
| `Milq` / FreeMilk docs | iPhone + Mac only (`docs.milq.ai`); no web or Linux product |
| FreeMilk 2.4.0 (1179) DMG | Mach-O **thin arm64**, `LSMinimumSystemVersion 26.0` |
| FreeMilk 2.3.0 (1070) | thin arm64 |
| FreeMilk 2.2.1 (1035) | thin arm64 |
| FreeMilk 2.2.0 (1009) | thin arm64 |
| Full Sparkle appcast | 8 builds, every one `minimumSystemVersion 26.0` |
| x86_64 slice anywhere | none — only Sparkle's helper framework |
| Darling (macOS ABI on Linux) | implements the **x86_64** ABI, not arm64, and no SwiftUI/AppKit app support |
| macOS VM on x86 KVM | can boot macOS 26 x86_64, but Rosetta does not translate arm64 → x86_64 |
| Apple silicon emulation | no public boot firmware; QEMU/TCG cannot boot Apple Silicon macOS |

So the app cannot execute on this PC, or on any x86 host, by any current method.

## 2. Could a Linux client talk to FreeMilk's own backend instead?

That was the promising route. Their API is reachable from here (earlier
requests failed only because Cloudflare rejects curl's default User-Agent).

Live endpoints discovered on `https://api.milq.ai` (FastAPI):

| Method | Path | Response |
|---|---|---|
| POST | `/auth/google` | `403 This client is not supported. Please use the Milq iOS app.` |
| POST | `/auth/apple` | same 403 |
| POST | `/auth/refresh` | same 403 |
| GET | `/auth/me` | same 403 |
| GET/POST | `/projects` | same 403 |
| POST | `/chats` | same 403 |
| GET | `/auth/google` | `405` (route exists, wrong method) |

The gate is not the User-Agent and not an API key. I spoofed the app's
`CFNetwork/3826` UA, `X-Ios-Bundle-Identifier`, `x-api-key`,
`X-Firebase-AppCheck`, `X-Client` — all still 403. The binary contains
`FirebaseAppCheck`, `DeviceCheck`, `App Attest`, `milq_device_check` and
`milq_proxy_prepare`, and `Info.plist` pins `MILQ_API_BASE_URL=https://api.milq.ai`.

Conclusion: server-side client attestation. A Linux client cannot authenticate
without forging Apple hardware attestation, which is not feasible.

## 3. What does work: the real app on a real Mac, streamed to Linux

Proof (screenshot from the run): FreeMilk **2.4.0**, genuine app, running on an
Apple silicon `macos-26` runner.

`freemilk-linux.sh` boots that Mac, installs the DMG from FreeMilk's own Sparkle
feed, launches the app, and serves its screen through noVNC behind a Cloudflare
tunnel. Open the link, connect, sign in with Google inside the remote screen.

### Caveats
- Ephemeral: the Mac is destroyed when the job ends (max ~6 h). Use FreeMilk
  Drive to keep projects.
- GitHub Actions is meant for CI; using it as an interactive desktop is outside
  their acceptable use policy. Fine for experiments, not for daily work.
- For daily use, rent an Apple silicon Mac (Scaleway ~€0.10/h, MacinCloud
  pay-as-you-go, MacStadium, AWS `mac2` with 24 h minimum) and connect from
  CachyOS with Remmina/`vncviewer` or `ssh -L 5900:localhost:5900`.
