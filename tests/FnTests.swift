import Foundation

@main struct FnTests {
  static func main() {
    for (length, gap) in [(143, 206), (80, 127), (71, 118), (260, 410)] {
      var pair = FnGesture()
      let t: UInt64 = 1_000_000_000
      let end = t + UInt64(length) * 1_000_000
      let next = end + UInt64(gap) * 1_000_000
      precondition(action(pair.press(at: t)) == INK_START)
      precondition(action(pair.release(at: end)) == INK_CANCEL)
      precondition(action(pair.press(at: next)) == INK_START)
      precondition(action(pair.release(at: next + 70_000_000)) == INK_NONE)
      precondition(ink_mode() == 2)
      precondition(action(pair.press(at: next + 900_000_000)) == INK_FINISH)
      _ = action(INK_RESET)
    }
    var fn = FnGesture()
    func action(_ event: Int?) -> Int {
      guard let event else { return INK_NONE }
      return Int(ink_event(UInt8(event)))
    }
    precondition(action(fn.press(at: 0)) == INK_START)
    precondition(action(fn.press(at: 1)) == INK_NONE)
    precondition(action(fn.release(at: 900_000_000)) == INK_FINISH)
    precondition(action(fn.release(at: 910_000_000)) == INK_NONE)
    _ = action(INK_RESET)
    precondition(action(fn.press(at: 1_000_000_000)) == INK_START)
    precondition(action(fn.release(at: 1_070_000_000)) == INK_CANCEL)
    precondition(action(fn.press(at: 1_160_000_000)) == INK_START)
    precondition(action(fn.release(at: 1_240_000_000)) == INK_NONE)
    precondition(action(fn.press(at: 4_000_000_000)) == INK_FINISH)
    precondition(action(fn.release(at: 4_080_000_000)) == INK_NONE)
    _ = action(INK_RESET)
    precondition(action(fn.press(at: 5_000_000_000)) == INK_START)
    precondition(fn.lock())
    precondition(action(INK_HANDS_FREE) == INK_NONE)
    precondition(action(fn.release(at: 5_100_000_000)) == INK_NONE)
    precondition(action(INK_ESCAPE) == INK_CANCEL)
  }
}
