import Cocoa

// The event tap has its own thread. Starting the microphone blocks the main one between the two
// taps of a double Fn, and macOS turns off a tap that answers late.
final class Keys {
  private(set) var tap: CFMachPort?
  private let lock = NSLock()
  private var paused = false, busy = false
  private var typing = 0
  // Counts key presses, so that a paste can tell whether anything was typed since the last one.
  var typed: Int { lock.withLock { typing } }
  // From the main thread: ignore keys while the guide is open, and keep Esc only while dictating.
  func update(paused: Bool, busy: Bool) {
    lock.withLock { (self.paused, self.busy) = (paused, busy) }
  }
  private var gesture = FnGesture()
  private var watchdog: Timer?
  private var space = false
  var handle: ((Int) -> Void)?
  func install() -> Bool {
    guard tap == nil else { return true }
    let mask: CGEventMask =
      (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue)
      | (1 << CGEventType.keyUp.rawValue)
    tap = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
      eventsOfInterest: mask,
      callback: { _, type, event, ctx in
        let keys = Unmanaged<Keys>.fromOpaque(ctx!).takeUnretainedValue()
        return keys.consume(type, event, at: DispatchTime.now().uptimeNanoseconds) ? nil : Unmanaged.passUnretained(event)
      }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    guard let tap else { return false }
    let thread = Thread {
      CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
      CGEvent.tapEnable(tap: tap, enable: true)
      CFRunLoopRun()
    }
    thread.name = "in.cleanseal.ink.keys"
    thread.qualityOfService = .userInteractive
    thread.start()
    return true
  }
  // macOS turns the tap off when Accessibility is taken away, and giving it back doesn't turn it on.
  func revive() -> Bool {
    guard let old = tap else { return install() }
    if CGEvent.tapIsEnabled(tap: old) { return true }
    CGEvent.tapEnable(tap: old, enable: true)
    if CGEvent.tapIsEnabled(tap: old) { return true }
    CFMachPortInvalidate(old)
    tap = nil
    return install()
  }
  @discardableResult private func send(_ input: Int) -> Bool {
    let (paused, busy) = lock.withLock { (self.paused, self.busy) }
    guard !paused, input != INK_ESCAPE || busy else { return false }
    handle?(input)
    return true
  }
  private func release(_ time: UInt64) {
    watchdog?.invalidate()
    watchdog = nil
    if let event = gesture.release(at: time) { send(event) }
  }
  // Only poll during a physical press. A lost flagsChanged must not leave the mic on.
  private func watchRelease() {
    watchdog?.invalidate()
    var misses = 0
    let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] timer in
      guard let self, self.gesture.down else {
        timer.invalidate()
        return
      }
      let physical = CGEventSource.flagsState(.hidSystemState).contains(.maskSecondaryFn)
      misses = physical ? 0 : misses + 1
      if misses == 2 { self.release(DispatchTime.now().uptimeNanoseconds) }
    }
    watchdog = timer
    RunLoop.current.add(timer, forMode: .common)
  }
  func consume(_ type: CGEventType, _ event: CGEvent, at now: UInt64) -> Bool {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      gesture = FnGesture()
      watchdog?.invalidate()
      space = false
      send(INK_ESCAPE)
      // Without the permission a tap that insists would hold up the whole keyboard.
      if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
      return false
    }
    let code = event.getIntegerValueField(.keyboardEventKeycode)
    if type == .flagsChanged {
      let fn = event.flags.contains(.maskSecondaryFn)
      if code == 63 && fn, let input = gesture.press(at: now) {
        watchRelease()
        send(input)
      } else if gesture.down && !fn {
        release(now)
      }
    }
    if code == 49 {
      if type == .keyUp && space {
        space = false
        return true
      }
      if type == .keyDown && (gesture.down || space) {
        if !space {
          space = true
          if gesture.lock() { send(INK_HANDS_FREE) }
        }
        return true
      }
    }
    // macOS may emit a synthetic Globe keyDown between two flagsChanged taps.
    // It isn't a chord. Only another physical shortcut should break the pair.
    // Depending on the keyboard it carries the code of Fn (63) or of Globe (179).
    if code == 63 || code == 179 { return false }
    if type == .keyDown {
      lock.withLock { typing += 1 }
      gesture.interrupt()
      if code == 53 { return send(INK_ESCAPE) }
      if gesture.down && !space { send(INK_ESCAPE) }
    }
    return false
  }
}
