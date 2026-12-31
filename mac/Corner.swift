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
  func edgeFrame(_ size: NSSize, in area: NSRect) -> NSRect {
    // Expand toward the workspace, never beyond the display or under the Dock.
    let center = top ? area.maxY - 92 : area.minY + 92
    return NSRect(x: right ? area.maxX - size.width : area.minX,
                  y: center - size.height / 2, width: size.width, height: size.height)
  }
}
