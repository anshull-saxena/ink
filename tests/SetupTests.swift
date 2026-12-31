import Cocoa

// Changes language both ways with the real packs, in a home folder of its own.
@main struct SetupTests {
  static func main() throws {
    _ = NSApplication.shared
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    precondition(home.contains("ink-home"), "run with CFFIXED_USER_HOME set to an empty ink-home folder")
    let file = URL(fileURLWithPath: home + "/Library/Application Support/in.cleanseal.ink/speech.tzf")
    for choice in [0, 1, 0, 1] {
      try Setup.change(to: choice)
      precondition(Setup.current == choice)
      let hash = try Setup.digest(file)
      precondition(hash == Setup.packs[choice].2)
      let recording = ink_start()
      precondition(recording != nil)
      ink_free(ink_stop(recording, false))
    }
    let again = try Setup.load()
    precondition(again && Setup.current == 1)
    let left = try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
    precondition(left == ["speech.tzf"], "\(left)")
    print("language changes both ways and stays")
  }
}
