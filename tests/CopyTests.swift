import Cocoa
@main struct CopyTests {
  static func main() {
    let clipboard = NSPasteboard.withUniqueName()
    defer { clipboard.releaseGlobally() }
    let text = String(repeating: "Kal ki meeting tomorrow. हिन्दी और English. ", count: 65)
    precondition(Target.copy(text, to: clipboard))
    precondition(clipboard.string(forType: .string) == text)
    let app = NSApplication.shared
    let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    let mic = InkButton(frame: .zero)
    panel.contentView = mic
    mic.show(.copied(String(text.prefix(280))))
    precondition(panel.frame.width == 310 && panel.frame.height == 100 && panel.isVisible)
    mic.show(.ready)
    precondition(!panel.isVisible)
    _ = app
  }
}
