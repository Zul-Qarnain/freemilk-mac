// macOS input injector for the FreeMilk web desktop bridge.
//
// Inside a headless VM the HID keyboard tap often drops synthetic key events,
// while posting straight to the frontmost app's pid works. Every typing path
// here verifies itself by reading the focused element's value back through the
// accessibility API, so the caller can fall back deterministically.
//
// Build: swiftc -O input.swift -o /tmp/fminput
import Foundation
import CoreGraphics
import ApplicationServices
import AppKit

let src = CGEventSource(stateID: .combinedSessionState)
let hid = CGEventSource(stateID: .hidSystemState)
let a = CommandLine.arguments

func num(_ i: Int) -> Double { i < a.count ? (Double(a[i]) ?? 0) : 0 }
func pt(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: num(x), y: num(y)) }
func post(_ e: CGEvent?) { e?.post(tap: .cghidEventTap) }

func frontApp() -> NSRunningApplication? { NSWorkspace.shared.frontmostApplication }

func postKey(_ e: CGEvent?) {
    guard let e = e else { return }
    if let pid = frontApp()?.processIdentifier { e.postToPid(pid) }
    e.post(tap: .cghidEventTap)
}

func focusedElement() -> AXUIElement? {
    guard let pid = frontApp()?.processIdentifier else { return nil }
    let app = AXUIElementCreateApplication(pid)
    var focused: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
          let el = focused else { return nil }
    return (el as! AXUIElement)
}

func focusedValue() -> String? {
    guard let el = focusedElement() else { return nil }
    var value: CFTypeRef?
    if AXUIElementCopyAttributeValue(el, kAXValueAttribute as CFString, &value) == .success,
       let s = value as? String { return s }
    var selected: CFTypeRef?
    if AXUIElementCopyAttributeValue(el, kAXSelectedTextAttribute as CFString, &selected) == .success,
       let s = selected as? String { return s }
    return nil
}

/// Write text straight into the focused control. Works for many native and
/// web text fields even when key events are ignored.
@discardableResult
func axSetFocused(_ s: String) -> Bool {
    guard let el = focusedElement() else { return false }
    let ok = AXUIElementSetAttributeValue(el, kAXValueAttribute as CFString, s as CFTypeRef) == .success
    if ok { return true }
    return AXUIElementSetAttributeValue(el, kAXSelectedTextAttribute as CFString, s as CFTypeRef) == .success
}

func unicodeEvent(_ s: String, down: Bool) -> CGEvent? {
    let units = Array(s.utf16)
    guard let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down) else { return nil }
    e.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
    return e
}

let cmd = a.count > 1 ? a[1] : ""

switch cmd {
case "trusted":
    print(AXIsProcessTrusted() ? "accessibility-granted" : "accessibility-missing")
    exit(AXIsProcessTrusted() ? 0 : 1)

case "frontmost":
    print(frontApp()?.localizedName ?? "?")
    print("focus=" + (focusedValue() ?? "<none>"))

case "axread":
    print(focusedValue() ?? "<none>")

case "activate":
    if let app = NSRunningApplication.runningApplications(withBundleIdentifier: "ai.milq.mobile").first {
        app.activate(options: [.activateAllWindows])
        print("activated")
    } else {
        print("not-running")
    }

case "move":
    post(CGEvent(mouseEventSource: hid, mouseType: .mouseMoved,
                 mouseCursorPosition: pt(2, 3), mouseButton: .left))
case "drag":
    post(CGEvent(mouseEventSource: hid, mouseType: .leftMouseDragged,
                 mouseCursorPosition: pt(2, 3), mouseButton: .left))
case "down", "up":
    let button = a.count > 4 ? Int(num(4)) : 0
    let b: CGMouseButton = button == 2 ? .right : .left
    let type: CGEventType
    if cmd == "down" { type = b == .right ? .rightMouseDown : .leftMouseDown }
    else { type = b == .right ? .rightMouseUp : .leftMouseUp }
    post(CGEvent(mouseEventSource: hid, mouseType: type,
                 mouseCursorPosition: pt(2, 3), mouseButton: b))
case "click":
    let button = a.count > 4 ? Int(num(4)) : 0
    let b: CGMouseButton = button == 2 ? .right : .left
    let p = pt(2, 3)
    post(CGEvent(mouseEventSource: hid, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: b))
    usleep(20_000)
    post(CGEvent(mouseEventSource: hid, mouseType: b == .right ? .rightMouseDown : .leftMouseDown,
                 mouseCursorPosition: p, mouseButton: b))
    usleep(30_000)
    post(CGEvent(mouseEventSource: hid, mouseType: b == .right ? .rightMouseUp : .leftMouseUp,
                 mouseCursorPosition: p, mouseButton: b))
case "scroll":
    post(CGEvent(scrollWheelEvent2Source: hid, units: .pixel, wheelCount: 1,
                 wheel1: Int32(num(2)), wheel2: 0, wheel3: 0))

case "key":
    let code = CGKeyCode(num(2))
    let flags = CGEventFlags(rawValue: UInt64(num(3)))
    let d = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true); d?.flags = flags
    postKey(d)
    usleep(12_000)
    let u = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false); u?.flags = flags
    postKey(u)
    // Return in a text field: also try the accessibility confirm action.
    if code == 36, let el = focusedElement() {
        usleep(30_000)
        AXUIElementPerformAction(el, kAXConfirmAction as CFString)
    }

case "type":
    let s = a.count > 2 ? a[2] : ""
    guard !s.isEmpty else { print("empty"); exit(0) }
    let before = focusedValue()
    postKey(unicodeEvent(s, down: true))
    usleep(15_000)
    postKey(unicodeEvent(s, down: false))
    usleep(150_000)
    var after = focusedValue()
    if after == before {
        if axSetFocused(s) {
            usleep(150_000)
            after = focusedValue()
        }
    }
    if after == before {
        print("nochange")
        exit(3)
    }
    print("typed")

case "paste":
    // Clipboard + Cmd+V through the pid, for long text and stubborn fields.
    let s = a.count > 2 ? a[2] : ""
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setString(s, forType: .string)
    usleep(80_000)
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: down)
        e?.flags = CGEventFlags(rawValue: 1 << 20)
        postKey(e)
    }
    print("pasted")

default:
    FileHandle.standardError.write(Data("unknown command\n".utf8))
    exit(2)
}
