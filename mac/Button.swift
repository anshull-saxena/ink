import Cocoa

enum Display {
  case ready, listening, finishing
  case error(String)
}
final class InkButton: NSView {
  var tap: (() -> Void)?
  var state: Display = .ready { didSet { needsDisplay = true } }
  var history: UInt64 = 0 { didSet { needsDisplay = true } }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) { tap?() }
  override func rightMouseDown(with event: NSEvent) {
    if case .ready = state { NSApp.terminate(nil) }
  }
  override func accessibilityPerformPress() -> Bool {
    tap?()
    return true
  }
  func show(_ newState: Display) {
    state = newState
    var width: CGFloat = 72
    var label = "Start dictation"
    switch state {
    case .ready: break
    case .listening: label = "Stop dictation"
    case .finishing: label = "Finishing dictation"
    case .error(let message):
      width = CGFloat(message.count) * 8 + 36
      label = message
    }
    setAccessibilityLabel(label)
    let visible = (window?.screen ?? NSScreen.main)?.visibleFrame ?? .zero
    window?.setFrame(
      NSRect(x: round(visible.midX - width / 2), y: visible.minY + 24, width: width, height: 44),
      display: true)
  }
  override func draw(_ dirtyRect: NSRect) {
    NSColor(srgbRed: 11 / 255, green: 12 / 255, blue: 14 / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()
    let orange = NSColor(srgbRed: 1, green: 75 / 255, blue: 19 / 255, alpha: 1)
    func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor = .white) {
      color.setFill()
      NSBezierPath(
        roundedRect: NSRect(x: x - w / 2, y: y - h / 2, width: w, height: h), xRadius: w / 2,
        yRadius: w / 2
      ).fill()
    }
    switch state {
    case .ready:
      let image =
        NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil)!.copy() as! NSImage
      image.isTemplate = false
      image.lockFocus()
      NSColor.white.set()
      NSRect(origin: .zero, size: image.size).fill(using: .sourceAtop)
      image.unlockFocus()
      image.draw(in: NSRect(x: 27, y: 11, width: 18, height: 22))
    case .listening:
      for i in 0..<15 {
        let amplitude = (history >> ((14 - i) * 4)) & 15
        bar(11.5 + CGFloat(i) * 3.5, 22, 2.5, 3 + 1.6 * CGFloat(amplitude), i == 7 ? orange : .white)
      }
    case .finishing:
      for i in 0..<3 {
        bar(28 + CGFloat(i * 8), 22, 4, 4, NSColor(white: 1 - CGFloat(i) * 0.2, alpha: 1))
      }
    case .error(let text):
      bar(14, 22, 6, 6, .systemRed)
      (text as NSString).draw(
        at: NSPoint(x: 27, y: 14),
        withAttributes: [
          .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
          .foregroundColor: NSColor.white,
        ])
    }
  }
}
