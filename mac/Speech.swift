import AVFoundation
import Foundation

// The real-time tap only copies frames; decoding and resampling stay off the UI and audio threads.
final class Speech {
  private var engine = AVAudioEngine()
  private var changes: NSObjectProtocol?
  private let queue = DispatchQueue(label: "in.cleanseal.ink.audio", qos: .userInitiated)
  private let slots = DispatchSemaphore(value: 64)
  private let lock = NSLock()
  private var accepting = false
  private var overflow = false
  private var resampler: AVAudioConverter?
  // The microphone went away for good. What was said before is still good.
  private(set) var broken = false
  private var recording: UnsafeMutableRawPointer?
  private let output = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!
  var meter: ((UInt8) -> Void)?
  var failed: (() -> Void)?
  func start() throws {
    guard let session = ink_start() else { throw CocoaError(.fileReadUnknown) }
    recording = session
    accepting = true
    do { try connect() } catch {
      stop(cancel: true) { _ in }
      throw error
    }
  }
  // Headphones that switch to their microphone, or are taken off, stop the engine without an error.
  // Carry on with whatever the input is now, in the same recording.
  private func reconnect(tries: Int = 3) {
    guard lock.withLock({ accepting }) else { return }
    disconnect()
    engine = AVAudioEngine()
    do { try connect() } catch {
      disconnect()
      guard tries > 1 else {
        fail()
        return
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
        self?.reconnect(tries: tries - 1)
      }
    }
  }
  private func disconnect() {
    if let changes { NotificationCenter.default.removeObserver(changes) }
    changes = nil
    engine.inputNode.removeTap(onBus: 0)
    engine.stop()
  }
  private func fail() {
    broken = true
    failed?()
  }
  private func connect() throws {
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.channelCount > 0, format.sampleRate > 0,
      let converter = AVAudioConverter(from: format, to: output)
    else { throw CocoaError(.fileReadUnknown) }
    converter.primeMethod = .none
    queue.async { self.resampler = converter }
    changes = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
    ) { [weak self] _ in self?.reconnect() }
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
        DispatchQueue.main.async { self.fail() }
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
    try engine.start()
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
        DispatchQueue.main.async { self.fail() }
        return
      }
      let n = Int(buffer.frameLength)
      guard n > 0, let pcm = buffer.floatChannelData?[0] else { return }
      let level = ink_level(recording, pcm, UInt(n))
      if level >= 0 { DispatchQueue.main.async { self.meter?(UInt8(level)) } }
      ink_push(recording, pcm, UInt(n))
      if status != .haveData { return }
    }
  }
  func stop(cancel: Bool, done: @escaping (String?) -> Void) {
    lock.withLock { accepting = false }
    disconnect()
    queue.async {
      if !cancel, !self.overflow, let converter = self.resampler { self.convert(nil, converter) }
      self.resampler = nil
      let result = ink_stop(self.recording, cancel)
      self.recording = nil
      let text = result.map { String(cString: $0) }
      ink_free(result)
      DispatchQueue.main.async { done(text) }
    }
  }
}
