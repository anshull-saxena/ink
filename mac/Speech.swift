import AVFoundation
import Foundation

// The real-time tap only copies frames; decoding and resampling stay off the UI and audio threads.
final class Speech {
  private let engine = AVAudioEngine()
  private let queue = DispatchQueue(label: "in.cleanseal.ink.audio", qos: .userInitiated)
  private let slots = DispatchSemaphore(value: 64)
  private let lock = NSLock()
  private var accepting = false
  private var overflow = false
  private var resampler: AVAudioConverter?
  private var recording: UnsafeMutableRawPointer?
  private let output = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!
  private var lastMeter = 0.0
  var meter: ((CGFloat) -> Void)?
  var failed: (() -> Void)?
  func start() throws {
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.channelCount > 0, format.sampleRate > 0,
      let converter = AVAudioConverter(from: format, to: output), let session = ink_start()
    else { throw CocoaError(.fileReadUnknown) }
    recording = session
    resampler = converter
    converter.primeMethod = .none
    accepting = true
    input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
      guard let self else { return }
      lock.lock()
      defer { lock.unlock() }
      guard accepting, !overflow, buffer.frameLength > 0 else { return }
      guard slots.wait(timeout: .now()) == .success,
        let copy = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength),
        let src = buffer.floatChannelData, let dst = copy.floatChannelData
      else {
        overflow = true
        DispatchQueue.main.async { self.failed?() }
        return
      }
      copy.frameLength = buffer.frameLength
      for i in 0..<Int(format.channelCount) {
        dst[i].update(from: src[i], count: Int(buffer.frameLength))
      }
      queue.async {
        self.convert(copy, converter)
        self.slots.signal()
      }
    }
    do { try engine.start() } catch {
      stop(cancel: true) { _ in }
      throw error
    }
  }
  private func convert(_ input: AVAudioPCMBuffer?, _ converter: AVAudioConverter) {
    var sent = false
    guard let buffer = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 4096) else { return }
    while true {
      var error: NSError?
      let status = converter.convert(to: buffer, error: &error) { _, state in
        guard let input else {
          state.pointee = .endOfStream
          return nil
        }
        if sent {
          state.pointee = .noDataNow
          return nil
        }
        sent = true
        state.pointee = .haveData
        return input
      }
      if status == .error {
        lock.lock()
        overflow = true
        lock.unlock()
        DispatchQueue.main.async { self.failed?() }
        return
      }
      let n = Int(buffer.frameLength)
      guard n > 0, let pcm = buffer.floatChannelData?[0] else { return }
      let now = ProcessInfo.processInfo.systemUptime
      if now - lastMeter > 0.05 {
        lastMeter = now
        let energy = UnsafeBufferPointer(start: pcm, count: n).reduce(Float(0)) { $0 + $1 * $1 }
        let level = min(1, CGFloat(sqrt(energy / Float(n))) * 12)
        DispatchQueue.main.async { self.meter?(level) }
      }
      ink_push(recording, pcm, UInt(n))
      if status != .haveData { return }
    }
  }
  func stop(cancel: Bool, done: @escaping (String?) -> Void) {
    engine.inputNode.removeTap(onBus: 0)
    engine.stop()
    lock.lock()
    accepting = false
    lock.unlock()
    queue.async {
      if !cancel, !self.overflow, let converter = self.resampler { self.convert(nil, converter) }
      self.resampler = nil
      let result = ink_stop(self.recording, cancel || self.overflow)
      self.recording = nil
      let text = result.map { String(cString: $0) }
      ink_free(result)
      DispatchQueue.main.async { done(text) }
    }
  }
}
