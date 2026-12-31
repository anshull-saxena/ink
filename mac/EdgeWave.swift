import Cocoa

// History contains 15 real 40 ms RMS measurements. Interpolate in time as well
// as along the edge; never manufacture activity with a repeating animation.
struct EdgeWave {
  private var heights = [CGFloat](repeating: 0, count: 15)
  private var goal: UInt64 = 0
  private var last: CFTimeInterval = 0
  var moving = false
  mutating func receive(_ history: UInt64, now: CFTimeInterval) {
    if !moving { last = now }
    goal = history
    moving = true
  }
  mutating func settle() {
    for i in heights.indices { heights[i] = CGFloat((goal >> (i * 4)) & 15) / 15 }
    moving = false
  }
  mutating func step(_ now: CFTimeInterval) {
    let dt = max(0, now - last)
    last = now
    moving = false
    for i in heights.indices {
      let target = CGFloat((goal >> (i * 4)) & 15) / 15
      let delta = target - heights[i]
      if abs(delta) < 0.005 { heights[i] = target; continue }
      heights[i] += delta * (1 - exp(-dt / (delta > 0 ? 0.033 : 0.068)))
      moving = true
    }
  }
  func displacement(_ position: CGFloat) -> CGFloat {
    let index = max(0, min(14, position * 14))
    let i = Int(index)
    let t = index - CGFloat(i)
    let a = heights[max(0, i - 1)], b = heights[i], c = heights[min(14, i + 1)]
    // Quadratic B-spline. Continuous slope, no overshoot at silence.
    let blended = 0.5 * (1-t) * (1-t) * a + (0.5 + t - t*t) * b + 0.5 * t*t * c
    return blended * sin(.pi * position)
  }
}
