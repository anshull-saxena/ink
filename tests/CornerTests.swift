import Cocoa

@main struct CornerTests {
  static func main() {
    for screen in [NSRect(x: 0, y: 72, width: 1280, height: 700),
                   NSRect(x: -1600, y: -500, width: 1600, height: 980)] {
      for value in 0..<4 {
        let corner = Corner(saved: value)
        let mic = corner.frame(NSSize(width: 28, height: 28), in: screen)
        let center = NSPoint(x: mic.midX, y: mic.midY)
        precondition(Corner(nearest: center, in: screen).saved == value)
        for width in [72, 300] {
          let expanded = corner.frame(NSSize(width: width, height: 44), in: screen)
          precondition(screen.contains(expanded) && expanded.contains(mic))
        }
      }
    }
  }
}
