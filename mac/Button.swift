import Cocoa

enum Display {
  case ready, listening, finishing
  case error(String), copied(String)
}
final class InkButton: NSView {
  var tap: (() -> Void)?
  var state: Display = .ready { didSet { needsDisplay = true } }
  private var wave = EdgeWave()
  private var stopFrames: (() -> Void)?
  private var hovered = false
  private var corner = Corner(saved: UserDefaults.standard.integer(forKey: "corner"))
  private var press: NSPoint?
  private var dragging = false
  private var idle: Bool { if case .ready = state { return true }; return false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  func receive(_ history: UInt64) {
    guard case .listening = state else { return }
    wave.receive(history, now: CACurrentMediaTime())
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      wave.settle()
      needsDisplay = true
      return
    }
    guard stopFrames == nil else { return }
    if #available(macOS 14, *) {
      let link = displayLink(target: self, selector: #selector(tick))
      link.add(to: .main, forMode: .common)
      stopFrames = { link.invalidate() }
    } else {
      let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
      RunLoop.main.add(timer, forMode: .common)
      stopFrames = { timer.invalidate() }
    }
  }
  @objc private func tick() {
    wave.step(CACurrentMediaTime())
    needsDisplay = true
    if !wave.moving { stopFrames?(); stopFrames = nil }
  }
  func reveal() {
    guard idle else { return }
    window?.alphaValue = 1
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.fade() }
  }
  func watchCorner() {
    NotificationCenter.default.addObserver(self, selector: #selector(relayout),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
  }
  @objc private func relayout() { show(state) }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    for area in trackingAreas { removeTrackingArea(area) }
    addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited], owner: self))
  }
  override func mouseEntered(with event: NSEvent) { hovered = true; fade() }
  override func mouseExited(with event: NSEvent) { hovered = false; fade() }
  private func fade() {
    needsDisplay = true
    NSAnimationContext.runAnimationGroup { context in
      context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.18
      window?.animator().alphaValue = idle && !hovered && !dragging ? 0.38 : 1
    }
  }
  override func mouseDown(with event: NSEvent) { press = NSEvent.mouseLocation }
  override func mouseDragged(with event: NSEvent) {
    guard idle, let press else { return }
    let p = NSEvent.mouseLocation
    if hypot(p.x - press.x, p.y - press.y) > 4 { dragging = true }
    if dragging { window?.setFrameOrigin(NSPoint(x: p.x - bounds.midX, y: p.y - bounds.midY)) }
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
        window?.setFrame(corner.edgeFrame(bounds.size, in: screen.visibleFrame), display: false)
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
    var width: CGFloat = 28
    var height: CGFloat = 108
    var label = "Start dictation"
    switch state {
    case .ready: width = 10; height = 60
    case .listening: label = "Stop dictation"
    case .finishing: width = 10; height = 60; label = "Finishing dictation"
    case .copied(let text):
      width = 310
      height = 100
      label = "Copied. " + text
    case .error(let message):
      height = 44
      width = CGFloat(message.count) * 8 + 36
      label = message
    }
    setAccessibilityLabel(label)
    stopFrames?(); stopFrames = nil
    wave = EdgeWave()
    press = nil; dragging = false
    guard let window, let screen = window.screen ?? NSScreen.main else { return }
    let area = screen.visibleFrame
    let frame = corner.edgeFrame(NSSize(width: width, height: height), in: area)
    window.setFrame(frame, display: true)
    hovered = frame.contains(NSEvent.mouseLocation)
    window.alphaValue = idle && !hovered ? 0.38 : 1
    window.orderFrontRegardless()
    fade()
  }
  private func drawEdge(_ orange: NSColor) {
    let live: Bool
    if case .listening = state { live = true } else { live = false }
    let length: CGFloat = live ? 96 : (idle ? 46 : 28)
    let path = NSBezierPath()
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    for i in 0...48 {
      let u = CGFloat(i) / 48
      let inset: CGFloat = 4 + (live ? 18 * wave.displacement(u) : 0)
      let point = NSPoint(x: corner.right ? bounds.width - inset : inset,
                          y: bounds.midY + (u - 0.5) * length)
      if i == 0 { path.move(to: point) } else { path.line(to: point) }
    }
    // A translucent hairline keeps the trace legible against both paper and dark glass.
    path.lineWidth = idle ? 4 : 5
    NSColor.white.withAlphaComponent(idle ? 0.85 : 0.6).setStroke()
    path.stroke()
    path.lineWidth = idle ? 2.5 : 3
    (idle && !hovered ? NSColor(white: 0.06, alpha: 1) : orange).setStroke()
    path.stroke()
  }
  override func draw(_ dirtyRect: NSRect) {
    NSColor.clear.setFill()
    bounds.fill(using: .copy)
    let orange = NSColor(srgbRed: 1, green: 75 / 255, blue: 19 / 255, alpha: 1)
    switch state {
    case .ready, .listening, .finishing: drawEdge(orange); return
    default: break
    }
    NSColor(srgbRed: 11 / 255, green: 12 / 255, blue: 14 / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: bounds, xRadius: idle ? 14 : 12, yRadius: idle ? 14 : 12).fill()
    switch state {
    case .ready, .listening, .finishing: break
    case .copied(let text):
      ("Copied  ·  ⌘V to paste" as NSString).draw(at: NSPoint(x: 16, y: 70),
        withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                         .foregroundColor: NSColor(srgbRed: 1, green: 0.51, blue: 0.33, alpha: 1)])
      (text as NSString).draw(with: NSRect(x: 16, y: 11, width: bounds.width - 32, height: 52),
        options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
        attributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.white])
    case .error(let text):
      orange.setFill()
      NSBezierPath(ovalIn: NSRect(x: 11, y: 19, width: 6, height: 6)).fill()
      (text as NSString).draw(
        at: NSPoint(x: 27, y: 14),
        withAttributes: [
          .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
          .foregroundColor: NSColor.white,
        ])
    }
  }
}
