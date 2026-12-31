import Cocoa

@main struct CopyTests {
  static func main() {
    let clipboard = NSPasteboard.withUniqueName()
    defer { clipboard.releaseGlobally() }
    let text = String(repeating: "Kal ki meeting tomorrow. हिन्दी और English. ", count: 65)
    precondition(Target.copy(text, to: clipboard))
    precondition(clipboard.string(forType: .string) == text)
    let app = NSApplication.shared
    let panel = NSPanel(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    let mic = InkButton(frame: .zero)
    panel.contentView = mic
    mic.show(.copied(String(text.prefix(280))))
    precondition(panel.frame.width == 310 && panel.frame.height == 100 && panel.isVisible)
    mic.show(.ready)
    precondition(panel.isVisible && panel.frame.width == 10)
    let anchor = panel.frame
    precondition(mic.bar.length == 24 && mic.bar.width == 1.5)
    _ = ink_event(UInt8(INK_DOWN))
    mic.show(.listening)
    precondition(mic.bar.length == 34 && mic.bar.width == 2)
    _ = ink_event(UInt8(INK_HANDS_FREE))
    mic.refreshMode()
    precondition(mic.bar.width == 3.5)
    mic.receive(255)
    RunLoop.current.run(until: Date().addingTimeInterval(0.4))
    precondition(panel.frame == anchor && panel.alphaValue == 1)
    _ = ink_event(UInt8(INK_RESET))
    mic.show(.ready)
    precondition(panel.isVisible && panel.frame.width == 10)
    _ = app
  }
}
