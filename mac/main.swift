import AVFoundation
import Cocoa

final class Ink: NSObject, NSApplicationDelegate {
  let keys = Keys()
  let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 72, height: 44),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
  let button = InkButton(frame: NSRect(x: 0, y: 0, width: 72, height: 44))
  private var speech: Speech?
  private var target: Target?
  private var generation = 0
  func applicationDidFinishLaunching(_ note: Notification) {
    do {
      guard try Setup.load() else {
        NSApp.terminate(nil)
        return
      }
    } catch {
      let alert = NSAlert()
      alert.messageText = "Ink couldn’t load its language."
      alert.informativeText =
        "On the first launch, keep Ink.app beside the original Setup folder. \(error.localizedDescription)"
      alert.runModal()
      NSApp.terminate(nil)
      return
    }
    NSApp.setActivationPolicy(.accessory)
    panel.hidesOnDeactivate = false
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
    button.setAccessibilityElement(true)
    button.setAccessibilityRole(.button)
    button.toolTip = "Hold Fn to dictate · Fn + Space for hands-free · Right-click to quit"
    button.tap = { [weak self] in self?.event(INK_CLICK) }
    panel.contentView = button
    button.show(.ready)
    panel.orderFrontRegardless()
    keys.handle = { [weak self] input in
      guard let self else { return false }
      if input == INK_ESCAPE && speech == nil && target == nil { return false }
      DispatchQueue.main.async { self.event(input) }
      return true
    }
    let options =
      [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    if AXIsProcessTrustedWithOptions(options) {
      _ = keys.install()
    } else {
      message("Allow Accessibility, then reopen")
    }
    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
      AVCaptureDevice.requestAccess(for: .audio) { _ in }
    }
  }
  func message(_ text: String) {
    generation += 1
    let id = generation
    button.show(.error(text))
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
      if id == self.generation { self.button.show(.ready) }
    }
  }
  func reset(_ error: String? = nil) {
    generation += 1
    _ = ink_event(UInt8(INK_RESET))
    speech = nil
    target = nil
    if let error { message(error) } else { button.show(.ready) }
  }
  func event(_ input: Int) {
    switch Int(ink_event(UInt8(input))) {
    case INK_START:
      generation += 1
      guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
        reset("Mic access needed")
        return
      }
      guard AXIsProcessTrusted() else {
        reset("Accessibility needed")
        return
      }
      _ = keys.install()
      guard let field = Target.current() else {
        reset("Focus a text field")
        return
      }
      target = field
      let mic = Speech()
      speech = mic
      mic.meter = { [weak self, weak mic] value in
        if let mic, self?.speech === mic { self?.button.history = value }
      }
      mic.failed = { [weak self, weak mic] in
        if let mic, self?.speech === mic {
          self?.event(INK_ESCAPE)
          self?.message("Audio interrupted")
        }
      }
      button.history = 0
      button.show(.listening)
      do { try mic.start() } catch { reset("Microphone unavailable") }
    case INK_FINISH:
      guard let mic = speech, let field = target else {
        reset()
        return
      }
      speech = nil
      button.show(.finishing)
      let id = generation
      mic.stop(cancel: false) { text in
        guard self.generation == id else { return }
        guard let text else {
          self.reset("Audio interrupted")
          return
        }
        guard !text.isEmpty else {
          self.reset("No speech heard")
          return
        }
        self.reset(field.insert(text))
      }
    case INK_CANCEL:
      speech?.stop(cancel: true) { _ in }
      reset()
    default: break
    }
  }
}
let app = NSApplication.shared
let delegate = Ink()
app.delegate = delegate
app.run()
