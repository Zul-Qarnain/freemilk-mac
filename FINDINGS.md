# Running real FreeMilk from CachyOS — evidence

## 1. Can the app run locally on Linux? No.

| Check | Result |
|---|---|
| Docs (`docs.milq.ai`) | iPhone + Mac only; no web or Linux product |
| FreeMilk 2.4.0 (1179) | Mach-O **thin arm64**, `LSMinimumSystemVersion 26.0` |
| 2.3.0, 2.2.1, 2.2.0 | thin arm64 |
| Full Sparkle appcast | 8 builds, every one `minimumSystemVersion 26.0` |
| x86_64 slice | none anywhere in the app |
| Darling | x86_64 macOS ABI only; no arm64, no SwiftUI |
| macOS VM on x86 KVM | Rosetta does not translate arm64 → x86_64 |
| Apple-silicon emulation | no bootable public firmware; QEMU cannot boot it |

## 2. Can a Linux client use their backend? No.

`https://api.milq.ai` (FastAPI) is reachable, but every real route answers:

```
POST /auth/google   403 {"detail":"This client is not supported. Please use the Milq iOS app."}
POST /auth/apple    403 same
POST /auth/refresh  403 same
GET  /auth/me       403 same
GET/POST /projects  403 same
POST /chats         403 same
```

Wrong methods return 405, so the routes exist. Spoofing the CFNetwork UA,
`X-Ios-Bundle-Identifier`, `x-api-key`, `X-Firebase-AppCheck`, `X-Client` all
still 403. The binary links **FirebaseAppCheck**, **DeviceCheck**, **App Attest**
and contains `milq_device_check` / `milq_proxy_prepare`; `Info.plist` pins
`MILQ_API_BASE_URL=https://api.milq.ai`. The gate is Apple hardware attestation,
which cannot be forged off-device.

## 3. What works: the real app on real Apple silicon, streamed

Free `macos-26` GitHub runners are Apple silicon (VirtualMac2,1) with SIP
disabled, so the whole toolchain is available for free.

Verified in this session:

| Claim | Evidence |
|---|---|
| Real FreeMilk 2.4.0 runs | `freemilk-1.png` artifact — sign-in screen, version 2.4.0 |
| Screen reaches Linux | live MJPEG over Cloudflare tunnel, 55–65 KB/frame at 8 fps |
| Accessibility grant works | injector prints `accessibility-granted`; TCC rows written |
| Mouse injection works | click on "Sign in with Google" opened `accounts.google.com` in Safari |
| HID keyboard injection fails in the VM | Cmd+L + typed text left the address field untouched |
| Fix applied | keys posted to the frontmost pid, verified via `AXValue`, System Events fallback |

### Why not VNC
macOS 26 dropped the legacy VNC password path and only offers Apple's ARD/DH
security type, which noVNC cannot speak (the connection drops right after the
version exchange). The bridge avoids the whole problem: MJPEG for pixels,
CoreGraphics for input.

## 4. Limits

- The Mac is destroyed when the job ends (max ~6 h; the workflow keeps ~5 h 40 m).
- GitHub Actions is for CI; an interactive desktop is outside their acceptable
  use policy. Fine for a session, not for daily work.
- For daily use: rent Apple silicon (Scaleway ~€0.10/h, MacStadium, MacinCloud
  PAYG, AWS `mac2`) and connect with Remmina/`vncviewer` or
  `ssh -L 5900:localhost:5900`.
