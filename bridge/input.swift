// Tiny macOS input injector for the FreeMilk web desktop bridge.
// Build: swiftc -O input.swift -o /tmp/fminput
import Foundation
import CoreGraphics
import ApplicationServices

let src = CGEventSource(stateID: .hidSystemState)
let a = CommandLine.arguments

func num(_ i: Int) -> Double { i < a.count ? (Double(a[i]) ?? 0) : 0 }
func pt(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: num(x), y: num(y)) }
func post(_ e: CGEvent?) { e?.post(tap: .cghidEventTap) }

let cmd = a.count > 1 ? a[1] : ""

switch cmd {
case "trusted":
    print(AXIsProcessTrusted() ? "accessibility-granted" : "accessibility-missing")
    exit(AXIsProcessTrusted() ? 0 : 1)

case "move":
    post(CGEvent(mouseEventSource: src, mouseType: .mouseMoved,
                 mouseCursorPosition: pt(2, 3), mouseButton: .left))
case "drag":
    post(CGEvent(mouseEventSource: src, mouseType: .leftMouseDragged,
                 mouseCursorPosition: pt(2, 3), mouseButton: .left))
case "down", "up":
    let button = a.count > 4 ? Int(num(4)) : 0
    let b: CGMouseButton = button == 2 ? .right : .left
    let type: CGEventType
    if cmd == "down" { type = b == .right ? .rightMouseDown : .leftMouseDown }
    else { type = b == .right ? .rightMouseUp : .leftMouseUp }
    post(CGEvent(mouseEventSource: src, mouseType: type,
                 mouseCursorPosition: pt(2, 3), mouseButton: b))
case "click":
    let button = a.count > 4 ? Int(num(4)) : 0
    let b: CGMouseButton = button == 2 ? .right : .left
    let p = pt(2, 3)
    post(CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: b))
    usleep(20_000)
    post(CGEvent(mouseEventSource: src, mouseType: b == .right ? .rightMouseDown : .leftMouseDown,
                 mouseCursorPosition: p, mouseButton: b))
    usleep(30_000)
    post(CGEvent(mouseEventSource: src, mouseType: b == .right ? .rightMouseUp : .leftMouseUp,
                 mouseCursorPosition: p, mouseButton: b))
case "scroll":
    post(CGEvent(scrollWheelEvent2Source: src, units: .pixel, wheelCount: 1,
                 wheel1: Int32(num(2)), wheel2: 0, wheel3: 0))
case "key":
    let code = CGKeyCode(num(2))
    let flags = CGEventFlags(rawValue: UInt64(num(3)))
    if let d = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true) { d.flags = flags; post(d) }
    if let u = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false) { u.flags = flags; post(u) }
case "text":
    let s = a.count > 2 ? a[2] : ""
    guard !s.isEmpty else { break }
    let units = Array(s.utf16)
    if let d = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true) {
        d.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        post(d)
    }
    if let u = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false) {
        u.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        post(u)
    }
default:
    FileHandle.standardError.write(Data("unknown command\n".utf8))
    exit(2)
}
