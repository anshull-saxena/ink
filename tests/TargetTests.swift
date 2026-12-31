import Carbon
import Cocoa

@main struct TargetTests {
  static func main() {
    // A space between two dictations, and nowhere else.
    for (before, text, want) in [
      (".", "How are you?", " How are you?"), ("a", "और", " और"), ("।", "और", " और"),
      (" ", "Hi", "Hi"), ("\n", "Hi", "Hi"), ("(", "Hi", "Hi"), ("“", "Hi", "Hi"), ("@", "sam", "sam"),
      ("a", ", then", ", then"), ("/", "docs", "docs"),
    ] as [(Character, String, String)] {
      let got = Target.spaced(text, after: before)
      precondition(got == want, "after \(before): \(got)")
    }
    precondition(Target.spaced("Hi", after: nil) == "Hi")
    // V is where the layout says it is.
    let all = [kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout as String]
    let layouts = TISCreateInputSourceList(all as CFDictionary, true).takeRetainedValue() as! [TISInputSource]
    func key(_ id: String) -> CGKeyCode? {
      for layout in layouts {
        let raw = TISGetInputSourceProperty(layout, kTISPropertyInputSourceID)!
        guard Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String == "com.apple.keylayout." + id,
          let data = TISGetInputSourceProperty(layout, kTISPropertyUnicodeKeyLayoutData) else { continue }
        return Target.pasteKey(in: Unmanaged<CFData>.fromOpaque(data).takeUnretainedValue() as Data)
      }
      return nil
    }
    for (id, want) in [("US", 9), ("French", 9), ("German", 9), ("Dvorak", 47), ("DVORAK-QWERTYCMD", 9), ("Colemak", 9)] as [(String, CGKeyCode)] {
      guard let got = key(id) else { print("no layout \(id) on this Mac"); continue }
      precondition(got == want, "\(id): \(got)")
    }
    print("spacing and paste key are right")
  }
}
