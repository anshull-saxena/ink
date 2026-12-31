import Cocoa
import CryptoKit

// Only setup and the Language menu see the installer assets. No network. The installed file's checksum identifies the choice.
enum Setup {
  static let packs = [
    ("en", "English", "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69"),
    ("hi", "हिन्दी (Hindi)", "8b936c34c4aa1857425c016e5e304db87419129d3509835fd539ade5ddd4a133"),
  ]
  /// Which of the packs is in use.
  private(set) static var current = 0
  private static var folder: URL {
    get throws {
      try FileManager.default.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
      ).appendingPathComponent("in.cleanseal.ink")
    }
  }
  /// The installer's Setup folder. macOS runs a freshly downloaded app from a hidden copy, where
  /// nothing is beside it, so ask for the folder when it isn't there.
  private static func source(_ code: String) throws -> URL {
    let beside = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Setup")
    let known = UserDefaults.standard.string(forKey: "setup").map { URL(fileURLWithPath: $0) }
    func pack(in folder: URL) -> URL? {
      let file = folder.appendingPathComponent(code + ".tzf")
      return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }
    for folder in [beside, known].compactMap({ $0 }) {
      if let file = pack(in: folder) { return file }
    }
    NSApp.activate(ignoringOtherApps: true)
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.message = "Choose the Setup folder that came with Ink. It holds the language files."
    panel.prompt = "Use Folder"
    while panel.runModal() == .OK, let folder = panel.url {
      for folder in [folder, folder.appendingPathComponent("Setup")] {
        if let file = pack(in: folder) {
          UserDefaults.standard.set(folder.path, forKey: "setup")
          return file
        }
      }
      panel.message = "There is no \(code).tzf in that folder. Choose the Setup folder from Ink-Setup.zip."
    }
    throw CocoaError(.userCancelled)
  }
  /// Checks the pack, loads it and only then puts it in place of the installed one.
  static func change(to choice: Int) throws {
    let fm = FileManager.default, pack = packs[choice], folder = try folder
    let from = try source(pack.0)
    try fm.createDirectory(
      at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let temp = folder.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: temp) }
    try fm.copyItem(at: from, to: temp)
    guard try temp.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
      try digest(temp) == pack.2, ink_load(temp.path, pack.0)
    else { throw CocoaError(.fileReadCorruptFile) }
    let file = folder.appendingPathComponent("speech.tzf")
    if fm.fileExists(atPath: file.path) {
      _ = try fm.replaceItemAt(file, withItemAt: temp)
    } else {
      try fm.moveItem(at: temp, to: file)
    }
    current = choice
  }
  static func digest(_ file: URL) throws -> String {
    let handle = try FileHandle(forReadingFrom: file)
    defer { try? handle.close() }
    var hash = SHA256()
    while let data = try handle.read(upToCount: 65536), !data.isEmpty { hash.update(data: data) }
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
  }
  static func load() throws -> Bool {
    let file = try folder.appendingPathComponent("speech.tzf")
    let hash = FileManager.default.fileExists(atPath: file.path) ? try digest(file) : nil
    if let i = packs.firstIndex(where: { $0.2 == hash }), ink_load(file.path, packs[i].0) {
      current = i
      return true
    }
    // First launch, or a damaged file: choose, and put a good one in its place.
    guard let choice = Welcome(first: true).run() else { return false }
    do { try change(to: choice) } catch CocoaError.userCancelled { return false }
    return true
  }
}
