import Foundation

// Times are uptime in nanoseconds, read on the thread of the event tap, which nothing else holds up.
struct FnGesture {
  private var pressed: UInt64?
  private var tap: UInt64?
  private var chord = false
  var down: Bool { pressed != nil }

  mutating func press(at time: UInt64) -> Int? {
    guard !down else { return nil }
    pressed = time
    chord = false
    defer { tap = nil }
    if let tap, time >= tap, time - tap <= 500_000_000 {
      chord = true
      return INK_HANDS_FREE
    }
    return INK_DOWN
  }
  mutating func release(at time: UInt64) -> Int? {
    guard let start = pressed else { return nil }
    pressed = nil
    guard !chord else { return nil }
    if time >= start && time - start <= 350_000_000 {
      tap = time
      return INK_SHORT_TAP
    }
    return INK_UP
  }
  mutating func interrupt() {
    tap = nil
    chord = true
  }
  mutating func lock() -> Bool {
    guard down, !chord else { return false }
    interrupt()
    return true
  }
}
