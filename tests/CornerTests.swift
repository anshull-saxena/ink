import Cocoa

@main struct CornerTests {
  static func main() {
    for screen in [NSRect(x: 0, y: 72, width: 1280, height: 700),
                   NSRect(x: -1600, y: -500, width: 1600, height: 980)] {
      for value in 0..<4 {
        let corner = Corner(saved: value)
        let mic = corner.edgeFrame(NSSize(width: 10, height: 60), in: screen)
        precondition(mic.maxX == screen.maxX || mic.minX == screen.minX)
        let center = NSPoint(x: mic.midX, y: mic.midY)
        precondition(Corner(nearest: center, in: screen).saved == value)
        for width in [28, 310] {
          let expanded = corner.edgeFrame(NSSize(width: width, height: 108), in: screen)
          precondition(screen.contains(expanded) && expanded.contains(mic))
        }
      }
    }
  }
}
