import Cocoa

enum Display {
  case ready, listening, finishing
  case error(String)
  case copied(String)
}
final class InkButton: NSView {
  var tap: (() -> Void)?
  var options: (() -> NSMenu?)?
  var state: Display = .ready { didSet { needsDisplay = true } }
  private(set) var bar = ink_bar(InkBar(), 0, 0, 0)
  private var level: UInt8 = 0
  private var lastFrame: CFTimeInterval = 0
  private var stopFrames: (() -> Void)?
  private var hovered = false
  private var corner = Corner(saved: UserDefaults.standard.integer(forKey: "corner"))
  private var press: NSPoint?
  private var dragging = false
  private var idle: Bool {
    if case .ready = state { return true }
    return false
  }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  func refreshMode() {
    guard case .listening = state else { return }
    bar = ink_bar(bar, ink_mode(), level, 0)
    needsDisplay = true
  }
  func receive(_ value: UInt8) {
    guard case .listening = state else { return }
    level = value
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
    guard stopFrames == nil else { return }
    lastFrame = CACurrentMediaTime()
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
    let now = CACurrentMediaTime()
    let previous = bar.length
    bar = ink_bar(bar, ink_mode(), level, now - lastFrame)
    lastFrame = now
    needsDisplay = true
    if previous == bar.length {
      stopFrames?()
      stopFrames = nil
    }
  }
  func reveal() {
    guard idle else { return }
    window?.alphaValue = 1
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.fade() }
  }
  func watchCorner() {
    NotificationCenter.default.addObserver(
      self, selector: #selector(relayout),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
  }
  @objc private func relayout() { show(state) }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    for area in trackingAreas { removeTrackingArea(area) }
    addTrackingArea(
      NSTrackingArea(
        rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited], owner: self))
  }
  override func mouseEntered(with event: NSEvent) {
    hovered = true
    fade()
  }
  override func mouseExited(with event: NSEvent) {
    hovered = false
    fade()
  }
  private func fade() {
    needsDisplay = true
    NSAnimationContext.runAnimationGroup { context in
      context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.18
      window?.animator().alphaValue = idle && !hovered && !dragging ? 0.18 : 1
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
    } else {
      tap?()
    }
  }
  override func rightMouseDown(with event: NSEvent) {
    if let menu = options?() { NSMenu.popUpContextMenu(menu, with: event, for: self) }
  }
  override func accessibilityPerformPress() -> Bool {
    tap?()
    return true
  }
  private static let small: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
    .foregroundColor: NSColor.white,
  ]
  static func width(of message: String) -> CGFloat {
    ceil((message as NSString).size(withAttributes: small).width) + 43
  }
  func show(_ newState: Display) {
    state = newState
    var width: CGFloat = 10
    var height: CGFloat = 78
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
      height = 44
      width = Self.width(of: message)
      label = message
    }
    setAccessibilityLabel(label)
    stopFrames?()
    stopFrames = nil
    level = 0
    bar = ink_bar(InkBar(), ink_mode(), level, 0)
    press = nil
    dragging = false
    guard let window, let screen = window.screen ?? NSScreen.main else { return }
    let area = screen.visibleFrame
    let frame = corner.edgeFrame(NSSize(width: width, height: height), in: area)
    window.setFrame(frame, display: true)
    hovered = frame.contains(NSEvent.mouseLocation)
    window.alphaValue = idle && !hovered ? 0.18 : 1
    window.orderFrontRegardless()
    fade()
  }
  private func drawEdge(_ orange: NSColor) {
    let x = corner.right ? bounds.maxX - 3 : bounds.minX + 3
    let rect = NSRect(
      x: x - bar.width / 2, y: bounds.midY - bar.length / 2, width: bar.width, height: bar.length)
    let neutral = NSColor(srgbRed: 0.45, green: 0.46, blue: 0.49, alpha: 1)
    (idle && !hovered ? neutral : orange).setFill()
    NSBezierPath(roundedRect: rect, xRadius: bar.width / 2, yRadius: bar.width / 2).fill()
  }
  override func draw(_ dirtyRect: NSRect) {
    NSColor.clear.setFill()
    bounds.fill(using: .copy)
    let orange = NSColor(srgbRed: 1, green: 75 / 255, blue: 19 / 255, alpha: 1)
    switch state {
    case .ready, .listening, .finishing:
      drawEdge(orange)
      return
    default: break
    }
    NSColor(srgbRed: 11 / 255, green: 12 / 255, blue: 14 / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: bounds, xRadius: idle ? 14 : 12, yRadius: idle ? 14 : 12).fill()
    switch state {
    case .ready, .listening, .finishing: break
    case .copied(let text):
      ("Copied  ·  ⌘V to paste" as NSString).draw(
        at: NSPoint(x: 16, y: 70),
        withAttributes: [
          .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
          .foregroundColor: NSColor(srgbRed: 1, green: 0.51, blue: 0.33, alpha: 1),
        ])
      (text as NSString).draw(
        with: NSRect(x: 16, y: 11, width: bounds.width - 32, height: 52),
        options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
        attributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.white])
    case .error(let text):
      orange.setFill()
      NSBezierPath(ovalIn: NSRect(x: 11, y: 19, width: 6, height: 6)).fill()
      (text as NSString).draw(
        at: NSPoint(x: 27, y: 14),
        withAttributes: Self.small)
    }
  }
}
