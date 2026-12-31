import Cocoa

enum Display {
  case ready, listening, finishing
  case error(String), copied(String)
}
final class InkButton: NSView {
  var tap: (() -> Void)?
  var state: Display = .ready { didSet { needsDisplay = true } }
  var history: UInt64 = 0 { didSet { needsDisplay = true } }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  private var corner = Corner(saved: UserDefaults.standard.integer(forKey: "corner"))
  private var press: NSPoint?
  private var dragging = false
  private var monitor: Any?
  private var pending: DispatchWorkItem?
  private var hotspot = NSRect.zero
  private var idle: Bool { if case .ready = state { return true }; return false }

  func reveal() {
    pending?.cancel(); pending = nil
    window?.orderFrontRegardless()
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.updateHover() }
  }
  func watchCorner() {
    // No transparent panel or idle timer: reappear only after a deliberate hover.
    monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
      self?.updateHover()
    }
    NotificationCenter.default.addObserver(self, selector: #selector(relayout),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
  }
  @objc private func relayout() { show(state) }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    for area in trackingAreas { removeTrackingArea(area) }
    addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited], owner: self))
  }
  override func mouseExited(with event: NSEvent) { updateHover() }
  private func updateHover() {
    guard idle, press == nil, let window else { return }
    let inside = hotspot.contains(NSEvent.mouseLocation)
    if inside == window.isVisible {
      pending?.cancel(); pending = nil
    } else if pending == nil {
      let work = DispatchWorkItem { [weak self] in
        guard let self else { return }
        pending = nil
        guard idle, press == nil, hotspot.contains(NSEvent.mouseLocation) == inside else { return }
        if inside { window.orderFrontRegardless() } else { window.orderOut(nil) }
      }
      pending = work
      DispatchQueue.main.asyncAfter(deadline: .now() + (inside ? 0.25 : 0.15), execute: work)
    }
  }
  override func mouseDown(with event: NSEvent) { press = NSEvent.mouseLocation }
  override func mouseDragged(with event: NSEvent) {
    guard idle, let press else { return }
    let p = NSEvent.mouseLocation
    if hypot(p.x - press.x, p.y - press.y) > 4 { dragging = true }
    if dragging { window?.setFrameOrigin(NSPoint(x: p.x - 14, y: p.y - 14)) }
  }
  override func mouseUp(with event: NSEvent) {
    guard press != nil else { return }
    press = nil
    if dragging {
      dragging = false
      let point = NSEvent.mouseLocation
      if let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) {
        corner = Corner(nearest: point, in: screen.visibleFrame)
        UserDefaults.standard.set(corner.saved, forKey: "corner")
        window?.setFrame(corner.frame(bounds.size, in: screen.visibleFrame), display: false)
      }
      show(.ready)
    } else { tap?() }
  }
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
    var height: CGFloat = 44
    var label = "Start dictation"
    switch state {
    case .ready: break
    case .listening: label = "Stop dictation"
    case .finishing: label = "Finishing dictation"
    case .copied(let text):
      width = 310
      height = 100
      label = "Copied. " + text
    case .error(let message):
      width = CGFloat(message.count) * 8 + 36
      label = message
    }
    setAccessibilityLabel(label)
    pending?.cancel(); pending = nil
    press = nil; dragging = false
    guard let window, let screen = window.screen ?? NSScreen.main else { return }
    let area = screen.visibleFrame
    hotspot = corner.frame(NSSize(width: 28, height: 28), in: area).insetBy(dx: -8, dy: -8)
    let size = idle ? NSSize(width: 28, height: 28) : NSSize(width: width, height: height)
    window.setFrame(corner.frame(size, in: area), display: true)
    if idle {
      window.orderOut(nil)
      updateHover()
    } else { window.orderFrontRegardless() }
  }
  override func draw(_ dirtyRect: NSRect) {
    NSColor(srgbRed: 11 / 255, green: 12 / 255, blue: 14 / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: bounds, xRadius: idle ? 14 : 12, yRadius: idle ? 14 : 12).fill()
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
      image.draw(in: NSRect(x: 8, y: 6, width: 12, height: 16))
    case .listening:
      for i in 0..<15 {
        let amplitude = (history >> ((14 - i) * 4)) & 15
        bar(11.5 + CGFloat(i) * 3.5, 22, 2.5, 3 + 1.6 * CGFloat(amplitude), i == 7 ? orange : .white)
      }
    case .finishing:
      for i in 0..<3 {
        bar(28 + CGFloat(i * 8), 22, 4, 4, NSColor(white: 1 - CGFloat(i) * 0.2, alpha: 1))
      }
    case .copied(let text):
      ("Copied  ·  ⌘V to paste" as NSString).draw(at: NSPoint(x: 16, y: 70),
        withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                         .foregroundColor: NSColor(srgbRed: 1, green: 0.51, blue: 0.33, alpha: 1)])
      (text as NSString).draw(with: NSRect(x: 16, y: 11, width: bounds.width - 32, height: 52),
        options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
        attributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.white])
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
