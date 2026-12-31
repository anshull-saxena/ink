import Carbon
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
  // Nil when the app doesn't say what has the focus. Slack, Discord and other web-based apps don't.
  let field: AXUIElement?
  private static var last: (field: AXUIElement, typed: Int)?
  static func current() -> Destination {
    guard AXIsProcessTrusted(),
      let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid()
    else { return .missing }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.15)
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else {
      // Pasting there is safe: if nothing reads the words, they stay on the clipboard and Ink says so.
      return IsSecureEventInputEnabled() ? .secure : .editor(Target(pid: pid, field: nil))
    }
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
  // The app may learn to name its field while you talk. A field that was known has to be the same.
  private func same(_ other: Target) -> Bool {
    guard pid == other.pid else { return false }
    guard let field else { return true }
    return other.field.map { CFEqual(field, $0) } ?? false
  }
  // "Hello." and "How are you" said one after the other need a space between them.
  static func spaced(_ text: String, after before: Character?) -> String {
    guard let before, let first = text.first, !before.isWhitespace,
      !"([{<«“‘\"'`/\\@#_-–—".contains(before), !first.isWhitespace,
      !",.!?;:)]}।".contains(first) else { return text }
    return " " + text
  }
  private func before(typed: Int) -> Character? {
    guard let field else { return nil }
    func read(_ name: String, _ argument: CFTypeRef? = nil) -> CFTypeRef? {
      var result: CFTypeRef?
      if let argument {
        AXUIElementCopyParameterizedAttributeValue(field, name as CFString, argument, &result)
      } else {
        AXUIElementCopyAttributeValue(field, name as CFString, &result)
      }
      return result
    }
    if let value = read(kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
      var range = CFRange()
      if AXValueGetValue(value as! AXValue, .cfRange, &range) {
        if range.location <= 0 { return nil }
        var one = CFRange(location: range.location - 1, length: 1)
        if let ask = AXValueCreate(.cfRange, &one),
          let text = read(kAXStringForRangeParameterizedAttribute, ask) as? String,
          let c = text.last { return c }
      }
    }
    // No caret to ask about: only a field that Ink itself wrote to last, with no key pressed since.
    guard let last = Self.last, last.typed == typed, CFEqual(last.field, field),
      let all = read(kAXValueAttribute) as? String else { return nil }
    return all.last
  }
  // The key that types V in the layout in use. On Dvorak the QWERTY position is K.
  static let qwerty: CGKeyCode = 9
  static func pasteKey() -> CGKeyCode {
    guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
      let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
    else { return qwerty }
    let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
    return pasteKey(in: data)
  }
  static func pasteKey(in layout: Data) -> CGKeyCode {
    layout.withUnsafeBytes { bytes in
      guard let keys = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return qwerty }
      func types(_ code: CGKeyCode) -> Bool {
        var dead: UInt32 = 0, count = 0, text = [UniChar](repeating: 0, count: 4)
        // With Command held, because "Dvorak - QWERTY ⌘" goes back to QWERTY.
        let status = UCKeyTranslate(
          keys, code, UInt16(kUCKeyActionDown), UInt32(cmdKey >> 8), UInt32(LMGetKbdType()),
          OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &count, &text)
        return status == noErr && count == 1 && text[0] == 118
      }
      return types(qwerty) ? qwerty : (0..<128).first(where: types) ?? qwerty
    }
  }
  func insert(_ text: String, typed: Int = 0, unread: @escaping () -> Void) -> Bool {
    guard case .editor(let other) = Self.current(), same(other) else { return false }
    let text = Self.spaced(text, after: other.before(typed: typed))
    let key = Self.pasteKey()
    // Some web editors claim AXSelectedText is writable but silently ignore writes.
    // Use the application's actual paste command and never retry a posted command.
    guard let down = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true),
          let up = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false)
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
      same(again) else { return false }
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
        if let field = again.field { Self.last = (field, typed) }
        board.clearContents()
        if !saved.isEmpty { board.writeObjects(saved) }
      } else { unread() }
    }
    return true
  }
}
