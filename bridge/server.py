#!/usr/bin/env python3
"""FreeMilk web desktop.

Runs on the Mac: streams the screen as MJPEG and forwards mouse/keyboard to
CoreGraphics through the compiled `fminput` helper. Lets a Linux browser drive
the genuine FreeMilk app with no VNC/ARD authentication involved.
"""
import json
import os
import re
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

HERE = os.path.dirname(os.path.abspath(__file__))
PORT = int(os.environ.get("FM_PORT", "8080"))
TOKEN = os.environ.get("FM_TOKEN", "")
HELPER = os.environ.get("FM_INPUT", "/tmp/fminput")

FRAME = None
FRAME_LOCK = threading.Lock()
FRAME_SEQ = 0
SCREEN = [1440, 900]


def log(*a):
    print(*a, file=sys.stderr, flush=True)


def run(cmd, timeout=20):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)


def detect_screen():
    try:
        out = run(["osascript", "-e",
                   'tell application "Finder" to get bounds of window of desktop']).stdout.strip()
        parts = [int(float(p)) for p in out.split(",")]
        if len(parts) == 4 and parts[2] > 0:
            SCREEN[0], SCREEN[1] = parts[2] - parts[0], parts[3] - parts[1]
    except Exception as e:
        log("screen detect failed:", e)
    log("screen:", SCREEN)


def ffmpeg_screen_index():
    try:
        p = run(["ffmpeg", "-hide_banner", "-f", "avfoundation",
                 "-list_devices", "true", "-i", ""], timeout=25)
        m = re.search(r"\[(\d+)\]\s+Capture screen 0", p.stderr)
        if m:
            return m.group(1)
    except Exception as e:
        log("avfoundation list failed:", e)
    return None


def store(frame):
    global FRAME, FRAME_SEQ
    with FRAME_LOCK:
        FRAME = frame
        FRAME_SEQ += 1


def capture_ffmpeg(index):
    cmd = [
        "ffmpeg", "-hide_banner", "-loglevel", "error",
        "-f", "avfoundation", "-capture_cursor", "1", "-framerate", "15",
        "-i", f"{index}:none",
        "-vf", "fps=8,scale='min(1800,iw)':-2",
        "-q:v", "6", "-f", "mjpeg", "-",
    ]
    log("capture via:", " ".join(cmd))
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    buf = b""
    try:
        while True:
            chunk = p.stdout.read(65536)
            if not chunk:
                break
            buf += chunk
            while True:
                s = buf.find(b"\xff\xd8")
                if s < 0:
                    buf = buf[-2:]
                    break
                e = buf.find(b"\xff\xd9", s + 2)
                if e < 0:
                    buf = buf[s:]
                    break
                store(buf[s:e + 2])
                buf = buf[e + 2:]
            if len(buf) > 4_000_000:
                buf = buf[-1_000_000:]
    finally:
        try:
            p.kill()
        except Exception:
            pass
        err = p.stderr.read(400).decode("utf-8", "replace")
        if err:
            log("ffmpeg stderr:", err)


def capture_screencapture():
    log("capture via: screencapture loop")
    tmp = "/tmp/fm_frame.jpg"
    while True:
        try:
            run(["screencapture", "-x", "-t", "jpg", tmp], timeout=15)
            with open(tmp, "rb") as f:
                data = f.read()
            if data.startswith(b"\xff\xd8"):
                store(data)
        except Exception as e:
            log("screencapture failed:", e)
        time.sleep(0.4)


def start_capture():
    idx = ffmpeg_screen_index()
    if idx is not None:
        t = threading.Thread(target=capture_ffmpeg, args=(idx,), daemon=True)
        t.start()
        deadline = time.time() + 12
        while time.time() < deadline:
            with FRAME_LOCK:
                if FRAME:
                    log("ffmpeg capture OK")
                    return
            time.sleep(0.5)
        log("ffmpeg produced no frames, falling back")
    threading.Thread(target=capture_screencapture, daemon=True).start()


def inject(args):
    try:
        subprocess.Popen([HELPER] + [str(x) for x in args],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception as e:
        log("inject failed:", e)


def inject_wait(args, timeout=8):
    try:
        p = subprocess.run([HELPER] + [str(x) for x in args],
                           capture_output=True, text=True, timeout=timeout)
        return (p.stdout or "").strip(), (p.stderr or "").strip()
    except Exception as e:
        log("inject_wait failed:", e)
        return "", str(e)


def osa_keystroke(s):
    """Fallback typing through System Events, which has its own TCC identity."""
    script = 'tell application "System Events" to keystroke "%s"' % s.replace("\\", "\\\\").replace('"', '\\"')
    try:
        subprocess.run(["osascript", "-e", script], capture_output=True, timeout=20)
    except Exception as e:
        log("osascript keystroke failed:", e)


def type_text(s):
    out, _ = inject_wait(["type", s])
    if out != "typed":
        log("helper type:", out or "(no output)")
        osa_keystroke(s)


def paste_text(s):
    out, _ = inject_wait(["paste", s])
    if out != "pasted":
        osa_keystroke(s)


def handle_input(ev):
    """Translate a browser event into an fminput command."""
    w, h = SCREEN
    kind = ev.get("t")

    def px(x, y):
        return int(max(0, min(1, float(x))) * w), int(max(0, min(1, float(y))) * h)

    if kind in ("move", "drag"):
        x, y = px(ev.get("x", 0), ev.get("y", 0))
        inject(["drag" if kind == "drag" else "move", x, y])
    elif kind in ("down", "up", "click"):
        x, y = px(ev.get("x", 0), ev.get("y", 0))
        inject([kind, x, y, int(ev.get("b", 0))])
    elif kind == "scroll":
        inject(["scroll", int(float(ev.get("dy", 0)))])
    elif kind == "key":
        inject(["key", int(ev.get("code", 0)), int(ev.get("flags", 0))])
    elif kind == "text":
        type_text(str(ev.get("s", "")))
    elif kind == "paste":
        paste_text(str(ev.get("s", "")))
    elif kind == "activate":
        out, _ = inject_wait(["activate"])
        if out != "activated":
            subprocess.Popen(["open", "-a", "/Applications/FreeMilk.app"],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        pass

    def authorized(self):
        if not TOKEN:
            return True
        qs = parse_qs(urlparse(self.path).query)
        if qs.get("t", [""])[0] == TOKEN:
            return True
        return self.headers.get("X-Token", "") == TOKEN

    def send_bytes(self, body, ctype, code=200):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/health":
            with FRAME_LOCK:
                size = len(FRAME) if FRAME else 0
            self.send_bytes(json.dumps({"ok": True, "screen": SCREEN,
                                        "frame": size, "seq": FRAME_SEQ}).encode(),
                            "application/json")
            return
        if path == "/":
            try:
                with open(os.path.join(HERE, "ui.html"), "rb") as f:
                    page = f.read()
            except Exception:
                self.send_bytes(b"ui.html missing", "text/plain", 500)
                return
            self.send_bytes(page.replace(b"__TOKEN__", TOKEN.encode()), "text/html; charset=utf-8")
            return
        if path == "/stream":
            if not self.authorized():
                self.send_bytes(b"no", "text/plain", 403)
                return
            self.send_response(200)
            self.send_header("Content-Type", "multipart/x-mixed-replace; boundary=fmframe")
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            last = -1
            try:
                while True:
                    with FRAME_LOCK:
                        frame, seq = FRAME, FRAME_SEQ
                    if frame is None or seq == last:
                        time.sleep(0.04)
                        continue
                    last = seq
                    self.wfile.write(b"--fmframe\r\nContent-Type: image/jpeg\r\n"
                                     b"Content-Length: " + str(len(frame)).encode() + b"\r\n\r\n")
                    self.wfile.write(frame)
                    self.wfile.write(b"\r\n")
                    self.wfile.flush()
            except Exception:
                return
        self.send_bytes(b"not found", "text/plain", 404)

    def do_POST(self):
        path = urlparse(self.path).path
        if path != "/input":
            self.send_bytes(b"not found", "text/plain", 404)
            return
        if not self.authorized():
            self.send_bytes(b"no", "text/plain", 403)
            return
        try:
            n = int(self.headers.get("Content-Length", "0"))
            ev = json.loads(self.rfile.read(n) or b"{}")
            handle_input(ev)
        except Exception as e:
            log("input error:", e)
        self.send_bytes(b'{"ok":true}', "application/json")


if __name__ == "__main__":
    detect_screen()
    start_capture()
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    srv.daemon_threads = True
    log(f"serving on http://127.0.0.1:{PORT}")
    srv.serve_forever()
