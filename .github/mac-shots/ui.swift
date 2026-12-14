// Small screen helper for the Store picture job: key presses, clicks and a list of the visible controls.
import AppKit
import ApplicationServices

let args = Array(CommandLine.arguments.dropFirst())
let src = CGEventSource(stateID: .hidSystemState)

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
  var v: AnyObject?
  return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
func frame(_ e: AXUIElement) -> CGRect {
  var p = CGPoint.zero, s = CGSize.zero
  if let v = attr(e, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
  if let v = attr(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
  return CGRect(origin: p, size: s)
}
struct Item { let depth: Int; let role: String; let text: String; let rect: CGRect; let el: AXUIElement }
func walk(_ e: AXUIElement, _ depth: Int, _ out: inout [Item]) {
  if depth > 40 || out.count > 3000 { return }
  let role = attr(e, kAXRoleAttribute) as? String ?? "?"
  let sub = attr(e, kAXSubroleAttribute) as? String ?? ""
  var parts: [String] = []
  for a in [kAXTitleAttribute, kAXDescriptionAttribute, kAXIdentifierAttribute, kAXHelpAttribute, kAXPlaceholderValueAttribute] {
    if let s = attr(e, a) as? String, !s.isEmpty { parts.append(s) }
  }
  if !sub.contains("Secure"), let v = attr(e, kAXValueAttribute) { parts.append("=" + String(describing: v).prefix(80)) }
  out.append(Item(depth: depth, role: role + (sub.isEmpty ? "" : "/" + sub), text: parts.joined(separator: " | "), rect: frame(e), el: e))
  for c in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] { walk(c, depth + 1, &out) }
}
func items() -> [Item] {
  var out: [Item] = []
  for app in NSWorkspace.shared.runningApplications where (app.bundleIdentifier ?? "").lowercased().contains("raycast") {
    let a = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(a, 4)
    for w in (attr(a, kAXWindowsAttribute) as? [AXUIElement]) ?? [] { walk(w, 0, &out) }
  }
  return out
}
func show(_ i: Item) {
  print(String(repeating: " ", count: i.depth) + "\(i.role) [\(i.text)] \(Int(i.rect.minX)),\(Int(i.rect.minY)) \(Int(i.rect.width))x\(Int(i.rect.height))")
}
func click(_ p: CGPoint) {
  CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
  usleep(150_000)
  CGEvent(mouseEventSource: src, mouseType: .leftMouseDown, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
  usleep(80_000)
  CGEvent(mouseEventSource: src, mouseType: .leftMouseUp, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
}

switch args.first ?? "" {
case "trusted":
  print("accessibility:", AXIsProcessTrusted())
case "key":  // key <code> [cmd] [shift] [opt] [ctrl]: real modifier key downs, then the key
  let code = CGKeyCode(args[1])!
  let mods: [(String, CGKeyCode, CGEventFlags)] = [("ctrl", 59, .maskControl), ("opt", 58, .maskAlternate), ("shift", 56, .maskShift), ("cmd", 55, .maskCommand)]
  let used = mods.filter { args.dropFirst(2).contains($0.0) }
  var flags: CGEventFlags = []
  for m in used { flags.insert(m.2); let e = CGEvent(keyboardEventSource: src, virtualKey: m.1, keyDown: true); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(40_000) }
  let d = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true); d?.flags = flags; d?.post(tap: .cghidEventTap); usleep(90_000)
  let u = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false); u?.flags = flags; u?.post(tap: .cghidEventTap); usleep(40_000)
  for m in used.reversed() { flags.remove(m.2); let e = CGEvent(keyboardEventSource: src, virtualKey: m.1, keyDown: false); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(40_000) }
case "scroll":  // scroll <lines>: at the mouse position, negative goes down
  CGEvent(scrollWheelEvent2Source: src, units: .line, wheelCount: 1, wheel1: Int32(args[1])!, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
  usleep(300_000)
case "dump":
  for i in items() where !i.text.isEmpty || i.rect.width > 0 { show(i) }
case "row":  // every control on the same line as the text
  let all = items()
  guard let hit = all.first(where: { $0.text.contains(args[1]) && $0.rect.height < 60 }) else { print("not found:", args[1]); exit(1) }
  for i in all where abs(i.rect.midY - hit.rect.midY) < 16 && i.rect.height < 60 { show(i) }
case "click":  // click <text> [nth]: first small control holding the text
  let hits = items().filter { $0.text.contains(args[1]) && $0.rect.width > 0 && $0.rect.height < 90 }
  let n = args.count > 2 ? Int(args[2])! : 0
  guard hits.count > n else { print("not found:", args[1]); exit(1) }
  show(hits[n]); click(CGPoint(x: hits[n].rect.midX, y: hits[n].rect.midY))
case "clickrow":  // click the last control on the same line as the text
  let all = items()
  guard let hit = all.first(where: { $0.text.contains(args[1]) && $0.rect.height < 60 }) else { print("not found:", args[1]); exit(1) }
  let same = all.filter { abs($0.rect.midY - hit.rect.midY) < 16 && $0.rect.height < 60 && $0.rect.width > 0 && $0.rect.minX > hit.rect.maxX }
  guard let t = same.max(by: { $0.rect.midX < $1.rect.midX }) else { print("no control beside:", args[1]); exit(1) }
  show(t); click(CGPoint(x: t.rect.midX, y: t.rect.midY))
case "windows":
  for w in (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]) ?? [] {
    print(w["kCGWindowOwnerName"] ?? "", w["kCGWindowName"] ?? "", w["kCGWindowLayer"] ?? "", w["kCGWindowBounds"] as? [String: Any] ?? [:])
  }
default:
  print("usage: trusted | key | dump | row | click | clickrow | windows"); exit(2)
}
