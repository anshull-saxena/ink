import AVFoundation
import Cocoa

/// The only normal window. It never captures audio or opens the microphone by itself.
final class Welcome: NSObject {
  private let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 498, height: 436),
    styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
  private let ink = NSColor(srgbRed: 11 / 255, green: 12 / 255, blue: 14 / 255, alpha: 1)
  private let accent = NSColor(srgbRed: 1, green: 75 / 255, blue: 19 / 255, alpha: 1)
  private var page = 0
  private var choice: Int?
  private let select = NSPopUpButton()
  private let first: Bool
  private var allow: [NSButton] = []
  init(first: Bool) {
    self.first = first
    super.init()
    window.title = "Ink by Cleanseal"
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    window.appearance = NSAppearance(named: .aqua)
    window.backgroundColor = NSColor(white: 0.978, alpha: 1)
    window.isReleasedWhenClosed = false
    window.delegate = self
    select.addItems(withTitles: Setup.packs.map { $0.1 })
    select.setAccessibilityLabel("Dictation language")
  }
  private func label(_ text: String, _ y: CGFloat, _ size: CGFloat, _ bold: Bool = false) {
    let v = NSTextField(wrappingLabelWithString: text)
    v.textColor = bold ? ink : NSColor(white: 0.29, alpha: 1)
    v.font = .systemFont(ofSize: size, weight: bold ? .bold : .regular)
    v.preferredMaxLayoutWidth = 410
    v.frame = NSRect(
      x: 42, y: 0, width: 410,
      height: ceil(v.cell!.cellSize(forBounds: NSRect(x: 0, y: 0, width: 410, height: 400)).height)
        + 3)
    v.frame.origin.y = y - v.frame.height
    window.contentView!.addSubview(v)
  }
  private func button(
    _ title: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ action: Selector
  ) -> NSButton {
    let v = NSButton(title: title, target: self, action: action)
    v.frame = NSRect(x: x, y: y, width: width, height: 36)
    v.bezelStyle = .rounded
    window.contentView!.addSubview(v)
    return v
  }
  private func render() {
    allow = []
    let content = NSView(frame: window.contentView!.bounds)
    window.contentView = content
    let mark = NSView(frame: NSRect(x: 46, y: 340, width: 5, height: 56))
    mark.wantsLayer = true
    mark.layer?.backgroundColor = accent.cgColor
    mark.layer?.cornerRadius = 2.5
    content.addSubview(mark)
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      let a = CAKeyframeAnimation(keyPath: "transform.scale.y")
      a.values = [0.28, 0.95, 0.56, 1]
      a.duration = 0.78
      a.calculationMode = .cubic
      mark.layer?.add(a, forKey: "voice")
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = 0
      fade.toValue = 1
      fade.duration = 0.22
      content.wantsLayer = true
      content.layer?.add(fade, forKey: "enter")
    }
    label("Ink   /   Cleanseal", 379, 15, true)
    content.subviews.last?.frame.origin.x = 65
    let end = first ? 3 : 1
    if first && page == 0 {
      label("Welcome to Ink.", 307, 38, true)
      label(
        "Thanks for installing Ink. Speak where you’d type. Your voice is transcribed on this Mac, even offline.",
        238, 17)
      label(
        "One straight line at the edge of your screen grows as you speak. A thicker line means hands-free.",
        149, 15)
    } else if first && page == 1 {
      label("Choose your language.", 308, 30, true)
      label(
        "You can change it any time from Ink’s menu bar icon. Ink doesn’t switch languages mid-sentence.",
        256, 15)
      select.frame = NSRect(x: 40, y: 166, width: 410, height: 34)
      content.addSubview(select)
      label(
        "Coming soon: hinglish-tiny-tdt. Romanized English + Hindi in the same sentence. Targets: ≤15 MiB, under 300 ms to partial text (p95).",
        151, 13)
    } else if page != end {
      label("Allow access on this Mac.", 308, 28, true)
      label(
        "Microphone lets Ink hear your dictation. Accessibility enables Fn and pasting into the active field.",
        254, 15)
      allow = [
        button("", 36, 151, 198, #selector(mic)), button("", 238, 151, 220, #selector(access)),
      ]
      showAccess()
      label(
        "In Privacy & Security, turn on Ink. Already on, but no ✓ here? An older copy of Ink had it: remove Ink from that list with −, then add it again.",
        139, 14)
    } else {
      label("Try your first sentence.", 309, 30, true)
      label(
        "Click in a note, hold Fn, speak, then release to insert. Double-tap Fn for hands-free. Tap Fn once to finish or press Esc to cancel.",
        252, 16)
      label(
        "While Ink owns Fn, the Globe emoji shortcut pauses. Quit Ink from the menu bar to restore it. If no field is found, Ink copies the text to your clipboard.",
        159, 14)
    }
    _ = button(page == 0 ? (first ? "Quit" : "Close") : "Back", 35, 26, 98, #selector(back))
    let primary = button(page == end ? "Done" : "Continue", 300, 26, 158, #selector(nextPage))
    primary.keyEquivalent = "\r"
    window.makeFirstResponder(primary)
  }
  // The ✓ appears while System Settings is still in front.
  private func showAccess() {
    guard allow.count == 2 else { return }
    let mic = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    let titles = [
      mic ? "Microphone ✓" : "Enable microphone",
      AXIsProcessTrusted() ? "Accessibility ✓" : "Enable Accessibility",
    ]
    for (button, title) in zip(allow, titles) where button.title != title { button.title = title }
  }
  @objc private func nextPage() {
    if page == (first ? 3 : 1) {
      choice = select.indexOfSelectedItem
      window.close()
      return
    }
    page += 1
    render()
  }
  @objc private func back() {
    if page == 0 {
      window.close()
    } else {
      page -= 1
      render()
    }
  }
  @objc private func mic() {
    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
      AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
        DispatchQueue.main.async { self?.showAccess() }
      }
    } else {
      open("Microphone")
    }
  }
  @objc private func access() {
    if !AXIsProcessTrusted() {
      _ = AXIsProcessTrustedWithOptions(
        [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }
    open("Accessibility")
  }
  private func open(_ pane: String) {
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)!)
  }
  func run() -> Int? {
    // In the Dock while it's open, so that it can be found again behind System Settings.
    NSApp.setActivationPolicy(.regular)
    window.center()
    render()
    NSApp.activate(ignoringOtherApps: true)
    let watch = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in self?.showAccess() }
    RunLoop.main.add(watch, forMode: .common)
    RunLoop.main.add(watch, forMode: .modalPanel)
    NSApp.runModal(for: window)
    watch.invalidate()
    NSApp.setActivationPolicy(.accessory)
    return choice
  }
}
extension Welcome: NSWindowDelegate {
  func windowWillClose(_ notification: Notification) { NSApp.stopModal() }
  func windowDidBecomeKey(_ notification: Notification) { showAccess() }
}
