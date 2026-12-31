import Cocoa

final class Keys {
  var tap: CFMachPort?
  private var down = false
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
  private func consume(_ type: CGEventType, _ event: CGEvent) -> Bool {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      down = false
      space = false
      _ = handle?(INK_ESCAPE)
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      return false
    }
    let code = event.getIntegerValueField(.keyboardEventKeycode)
    if type == .flagsChanged {
      let fn = event.flags.contains(.maskSecondaryFn)
      if code == 63 && fn && !down {
        down = true
        _ = handle?(INK_DOWN)
      } else if down && !fn {
        down = false
        _ = handle?(INK_UP)
      }
    }
    if code == 49 {
      if type == .keyUp && space {
        space = false
        return true
      }
      if type == .keyDown && (down || space) {
        if !space {
          space = true
          _ = handle?(INK_HANDS_FREE)
        }
        return true
      }
    }
    if type == .keyDown && code == 53 { return handle?(INK_ESCAPE) ?? false }
    if type == .keyDown && down && !space { _ = handle?(INK_ESCAPE) }
    return false
  }
}
