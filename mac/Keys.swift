import Cocoa

final class Keys {
  var tap: CFMachPort?
  private var gesture = FnGesture()
  private var watchdog: Timer?
  private var space = false
  var handle: ((Int) -> Bool)?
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
        return keys.consume(type, event) ? nil : Unmanaged.passUnretained(event)
      }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    guard let tap else { return false }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    return true
  }
  private func release(_ time: UInt64) {
    watchdog?.invalidate()
    watchdog = nil
    if let event = gesture.release(at: time) { _ = handle?(event) }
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
    RunLoop.main.add(timer, forMode: .common)
  }
  private func consume(_ type: CGEventType, _ event: CGEvent) -> Bool {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      gesture = FnGesture()
      watchdog?.invalidate()
      space = false
      _ = handle?(INK_ESCAPE)
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      return false
    }
    let code = event.getIntegerValueField(.keyboardEventKeycode)
    if type == .flagsChanged {
      let fn = event.flags.contains(.maskSecondaryFn)
      if code == 63 && fn, let input = gesture.press(at: event.timestamp) {
        watchRelease()
        _ = handle?(input)
      } else if gesture.down && !fn {
        release(event.timestamp)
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
          if gesture.lock() { _ = handle?(INK_HANDS_FREE) }
        }
        return true
      }
    }
    // macOS may emit a synthetic Globe keyDown between two flagsChanged taps.
    // It isn't a chord. Only another physical shortcut should break the pair.
    if code == 63 { return false }
    if type == .keyDown {
      gesture.interrupt()
      if code == 53 { return handle?(INK_ESCAPE) ?? false }
      if gesture.down && !space { _ = handle?(INK_ESCAPE) }
    }
    return false
  }
}
