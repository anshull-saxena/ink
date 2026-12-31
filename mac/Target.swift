import Cocoa

// A target has to read the string before we restore the previous clipboard.
private final class PendingPaste: NSObject, NSPasteboardItemDataProvider {
  let text: String
  private(set) var read = false
  init(_ text: String) { self.text = text }
  func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem,
                  provideDataForType type: NSPasteboard.PasteboardType) {
    if type == .string { read = item.setString(text, forType: type) }
  }
}

enum Destination {
  case secure, missing, editor(Target)
}
struct Target {
  let pid: pid_t
  let field: AXUIElement
  static func current() -> Destination {
    guard AXIsProcessTrusted(),
      let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid()
    else { return .missing }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.15)
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return .missing }
    let field = value as! AXUIElement
    func attribute(_ name: String) -> CFTypeRef? {
      var result: CFTypeRef?
      AXUIElementCopyAttributeValue(field, name as CFString, &result)
      return result
    }
    if attribute(kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole { return .secure }
    let role = attribute(kAXRoleAttribute) as? String ?? ""
    var writable: DarwinBoolean = false
    AXUIElementIsAttributeSettable(field, kAXSelectedTextAttribute as CFString, &writable)
    guard writable.boolValue || attribute("AXEditable") as? Bool == true ||
      [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) else { return .missing }
    return .editor(Target(pid: pid, field: field))
  }
  static func copy(_ text: String, to board: NSPasteboard = .general) -> Bool {
    board.clearContents()
    return board.setString(text, forType: .string)
  }
  func insert(_ text: String, unread: @escaping () -> Void) -> Bool {
    guard case .editor(let other) = Self.current(), pid == other.pid, CFEqual(field, other.field)
    else { return false }
    // Some web editors claim AXSelectedText is writable but silently ignore writes.
    // Use the application's actual paste command and never retry a posted command.
    guard let down = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true),
          let up = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: false)
    else { return false }
    let board = NSPasteboard.general
    let start = board.changeCount
    var saved = [NSPasteboardItem]()
    for item in board.pasteboardItems ?? [] {
      let copy = NSPasteboardItem()
      for type in item.types {
        guard let data = item.data(forType: type), copy.setData(data, forType: type) else { return false }
      }
      saved.append(copy)
    }
    guard board.changeCount == start, case .editor(let again) = Self.current(),
      pid == again.pid, CFEqual(field, again.field) else { return false }
    let paste = NSPasteboardItem()
    let promise = PendingPaste(text)
    guard paste.setDataProvider(promise, forTypes: [.string]) else { return false }
    paste.setString("", forType: .init("org.nspasteboard.TransientType"))
    board.clearContents()
    guard board.writeObjects([paste]) else { return false }
    let stamp = board.changeCount
    down.flags = .maskCommand
    up.flags = .maskCommand
    down.postToPid(pid)
    up.postToPid(pid)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
      guard board.changeCount == stamp else { return }
      if promise.read {
        board.clearContents()
        if !saved.isEmpty { board.writeObjects(saved) }
      } else { unread() }
    }
    return true
  }
}
