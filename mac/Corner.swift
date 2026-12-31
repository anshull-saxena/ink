import Cocoa

struct Corner {
  var right: Bool
  var top: Bool
  init(saved: Int) {
    right = saved & 1 == 0
    top = saved & 2 != 0
  }
  init(nearest point: NSPoint, in area: NSRect) {
    right = point.x >= area.midX
    top = point.y >= area.midY
  }
  var saved: Int { (right ? 0 : 1) + (top ? 2 : 0) }
  func frame(_ size: NSSize, in area: NSRect) -> NSRect {
    NSRect(x: right ? area.maxX - size.width - 8 : area.minX + 8,
           y: top ? area.maxY - size.height - 8 : area.minY + 8,
           width: size.width, height: size.height)
  }
}
