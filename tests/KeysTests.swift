import Cocoa

// Sends the events of a real keyboard through the handler of the event tap, without posting anything to the system.
@main struct KeysTests {
  static func main() {
    func event(_ type: CGEventType, _ code: Int64, fn: Bool = false) -> CGEvent {
      let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: type != .keyUp)!
      e.type = type
      e.setIntegerValueField(.keyboardEventKeycode, value: code)
      e.flags = fn ? .maskSecondaryFn : []
      return e
    }
    func modes(tap: UInt64, gap: UInt64, globe: Int64?) -> [UInt8] {
      let keys = Keys()
      keys.handle = { input in _ = ink_event(UInt8(input)) }
      var now: UInt64 = 1_000_000_000, seen = [UInt8]()
      func send(_ e: CGEvent) { _ = keys.consume(e.type, e, at: now); seen.append(ink_mode()) }
      for _ in 0..<2 {
        send(event(.flagsChanged, 63, fn: true))
        now += tap * 1_000_000
        send(event(.flagsChanged, 63))
        if let globe { send(event(.keyDown, globe)); send(event(.keyUp, globe)) }
        now += gap * 1_000_000
      }
      let locked = ink_mode()
      now += 2_000_000_000
      send(event(.flagsChanged, 63, fn: true))
      let after = ink_mode()
      _ = ink_event(UInt8(INK_RESET))
      return [locked, after]
    }
    for globe in [nil, 63, 179] as [Int64?] {
      for (tap, gap) in [(70, 120), (143, 206), (260, 410), (330, 300)] as [(UInt64, UInt64)] {
        let got = modes(tap: tap, gap: gap, globe: globe)
        guard got == [2, 0] else {
          print("FAIL tap \(tap) ms, gap \(gap) ms, Globe event \(globe.map(String.init) ?? "none"): \(got)")
          exit(1)
        }
      }
    }
    print("double Fn stays on, one press ends it")
  }
}
