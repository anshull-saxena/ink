import Foundation
@main struct WaveTests {
  static func main() {
    for fps in [60, 120] {
      var wave = EdgeWave()
      wave.receive(0xFFFFFFFFFFFFFFF, now: 0)
      for i in 1...fps {
        let previous = wave.displacement(0.5)
        wave.step(Double(i) / Double(fps))
        let next = wave.displacement(0.5)
        precondition(next >= previous && next - previous < 0.41)
        precondition(abs(wave.displacement(1)) < 0.001 && wave.displacement(0) == 0)
      }
      precondition(!wave.moving && wave.displacement(0.5) > 0.99)
      wave.receive(0, now: 1)
      for i in 1...fps { wave.step(1 + Double(i) / Double(fps)) }
      precondition(!wave.moving && wave.displacement(0.5) == 0)
    }
  }
}
