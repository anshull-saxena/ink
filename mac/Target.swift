import Cocoa

struct Target {
  let pid: pid_t
  let field: AXUIElement
  static func current() -> Target? {
    guard AXIsProcessTrusted(),
      let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid()
    else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.15)
    var value: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    let field = value as! AXUIElement
    var role: CFTypeRef?
    AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &role)
    if role as? String == kAXSecureTextFieldSubrole { return nil }
    return Target(pid: pid, field: field)
  }
  func insert(_ text: String) -> String? {
    guard let other = Self.current(), pid == other.pid, CFEqual(field, other.field) else {
      return "Focus changed"
    }
    // Native macOS text controls support selection replacement without a clipboard round trip.
    var writable: DarwinBoolean = false
    if AXUIElementIsAttributeSettable(field, kAXSelectedTextAttribute as CFString, &writable)
      == .success && writable.boolValue
    {
      return AXUIElementSetAttributeValue(
        field, kAXSelectedTextAttribute as CFString, text as CFString) == .success
        ? nil : "Paste blocked"
    }
    guard let down = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true),
      let up = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: false)
    else { return "Paste blocked" }
    let board = NSPasteboard.general
    let start = board.changeCount
    var saved = [NSPasteboardItem]()
    for item in board.pasteboardItems ?? [] {
      let copy = NSPasteboardItem()
      for type in item.types {
        guard let data = item.data(forType: type), copy.setData(data, forType: type) else {
          return "Clipboard busy"
        }
      }
      saved.append(copy)
    }
    guard board.changeCount == start, let again = Self.current(), pid == again.pid,
      CFEqual(field, again.field)
    else { return "Focus changed" }
    let paste = NSPasteboardItem()
    paste.setString(text, forType: .string)
    paste.setString("", forType: .init("org.nspasteboard.TransientType"))
    board.clearContents()
    guard board.writeObjects([paste]) else {
      board.writeObjects(saved)
      return "Paste blocked"
    }
    let stamp = board.changeCount
    down.flags = .maskCommand
    up.flags = .maskCommand
    down.postToPid(pid)
    up.postToPid(pid)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
      guard board.changeCount == stamp else { return }
      board.clearContents()
      if !saved.isEmpty { board.writeObjects(saved) }
    }
    return nil
  }
}
