import Cocoa
import CryptoKit

// Only setup sees the installer assets. No network, discovery, or alternate
// pack on failure. The installed file's checksum identifies the choice.
enum Setup {
  static let packs = [
    ("en", "English", "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69"),
    ("hi", "हिन्दी (Hindi)", "8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133"),
  ]
  static func digest(_ file: URL) throws -> String {
    let handle = try FileHandle(forReadingFrom: file)
    defer { try? handle.close() }
    var hash = SHA256()
    while let data = try handle.read(upToCount: 65536), !data.isEmpty { hash.update(data: data) }
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
  }
  static func load() throws -> Bool {
    let fm = FileManager.default
    let folder = try fm.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("in.cleanseal.ink")
    let file = folder.appendingPathComponent("speech.tzf")
    if !fm.fileExists(atPath: file.path) {
      let alert = NSAlert()
      alert.messageText = "Which language will you dictate in?"
      alert.informativeText =
        "Choose one language for Ink. It stays on this Mac and works offline. Ink can’t switch languages mid-sentence.\n\nComing soon: hinglish-tiny-tdt\nOur open-source model for switching between English and Hindi in one sentence, with Romanized output. Offline CPU targets: up to 15 MiB on disk and under 300 ms to partial text (p95)."
      let select = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 290, height: 32))
      select.addItems(withTitles: packs.map { $0.1 })
      alert.accessoryView = select
      alert.addButton(withTitle: "Use this language")
      alert.addButton(withTitle: "Quit")
      NSApp.activate(ignoringOtherApps: true)
      guard alert.runModal() == .alertFirstButtonReturn else { return false }
      let pack = packs[select.indexOfSelectedItem]
      let source = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent(
        "Setup/\(pack.0).tzf")
      try fm.createDirectory(
        at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      let temp = folder.appendingPathComponent(UUID().uuidString)
      defer { try? fm.removeItem(at: temp) }
      try fm.copyItem(at: source, to: temp)
      guard try temp.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
        try digest(temp) == pack.2
      else { throw CocoaError(.fileReadCorruptFile) }
      try fm.moveItem(at: temp, to: file)
    }
    let hash = try digest(file)
    guard let pack = packs.first(where: { $0.2 == hash }), ink_load(file.path, pack.0) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return true
  }
}
