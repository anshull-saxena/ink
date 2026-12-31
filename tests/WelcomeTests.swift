import Cocoa

@main struct WelcomeTests {
  static func main() {
    _ = NSApplication.shared
    var i = 0
    let steps = ["Continue", "Continue", "Continue", "Done"]
    let timer = Timer(timeInterval: 0.35, repeats: true) { timer in
      guard let view = NSApp.modalWindow?.contentView else { fatalError("Missing welcome window") }
      let buttons = view.subviews.compactMap { $0 as? NSButton }
      if i == 1 {
        precondition(view.subviews.compactMap { $0 as? NSPopUpButton }.first?.numberOfItems == 2)
      }
      if i == 2 { precondition(buttons.count == 4) }
      guard let next = buttons.first(where: { $0.title == steps[i] }) else {
        fatalError("Missing next button")
      }
      i += 1
      if i == steps.count { timer.invalidate() }
      next.performClick(nil)
    }
    RunLoop.main.add(timer, forMode: .modalPanel)
    precondition(Welcome(first: true).run() == 0 && i == 4)
  }
}
