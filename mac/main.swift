import AVFoundation
import Cocoa
import ServiceManagement

final class Ink: NSObject, NSApplicationDelegate {
  let keys = Keys()
  private var status: NSStatusItem?
  private var guiding = false { didSet { watch() } }
  private func watch() { keys.update(paused: guiding, busy: speech != nil || target != nil) }
  private func installMenu() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    status = item
    item.button?.image = NSImage(
      systemSymbolName: "mic.fill", accessibilityDescription: "Ink by Cleanseal")
    item.button?.toolTip = "Ink by Cleanseal"
    item.menu = makeMenu()
  }
  // The same menu behind the menu bar icon and a right click on the bar. Built again each time it opens.
  private func makeMenu() -> NSMenu {
    let menu = NSMenu()
    menu.autoenablesItems = false
    menu.delegate = self
    fill(menu)
    return menu
  }
  private var free: Bool { !guiding && speech == nil && target == nil }
  private func fill(_ menu: NSMenu) {
    menu.removeAllItems()
    func add(_ title: String, _ action: Selector?, to menu: NSMenu, on: Bool = true, tick: Bool = false)
      -> NSMenuItem
    {
      let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
      item.target = self
      item.isEnabled = on
      item.state = tick ? .on : .off
      return item
    }
    _ = add(speech == nil ? "Start Dictation" : "Finish Dictation", #selector(toggle), to: menu,
      on: !guiding && (speech != nil || target == nil))
    _ = add("Hold Fn, or double-tap it for hands-free", nil, to: menu, on: false)
    menu.addItem(.separator())
    let languages = NSMenu()
    languages.autoenablesItems = false
    for (i, pack) in Setup.packs.enumerated() {
      add(pack.1, #selector(setLanguage), to: languages, on: free, tick: i == Setup.current).tag = i
    }
    add("Language", nil, to: menu).submenu = languages
    if Bundle.main.bundleURL.pathExtension == "app" {
      _ = add("Open at Login", #selector(toggleLogin), to: menu,
        tick: SMAppService.mainApp.status == .enabled)
    }
    _ = add("Setup & Permissions…", #selector(openGuide), to: menu, on: free)
    menu.addItem(.separator())
    let quit = menu.addItem(
      withTitle: "Quit Ink", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    quit.target = NSApp
  }
  // After the menu has closed and the keyboard is back with the app you were in.
  @objc private func toggle() {
    DispatchQueue.main.async { self.event(INK_CLICK) }
  }
  @objc private func setLanguage(_ item: NSMenuItem) {
    guard free, item.tag != Setup.current else { return }
    do {
      try Setup.change(to: item.tag)
      message("Now listening for \(Setup.packs[item.tag].1)")
    } catch CocoaError.userCancelled {
    } catch { message("Couldn’t load that language") }
  }
  @objc private func toggleLogin() {
    do {
      if SMAppService.mainApp.status == .enabled {
        try SMAppService.mainApp.unregister()
      } else {
        try SMAppService.mainApp.register()
      }
    } catch { SMAppService.openSystemSettingsLoginItems() }
  }
  @objc private func openGuide() {
    guard free else { return }
    guiding = true
    _ = Welcome(first: false).run()
    guiding = false
    refreshAccess()
  }
  private let globe = GlobeAction()
  private var termination: DispatchSourceSignal?
  func applicationWillTerminate(_ note: Notification) { globe.restore() }
  let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 10, height: 60),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
  let button = InkButton(frame: NSRect(x: 0, y: 0, width: 10, height: 60))
  private var speech: Speech? { didSet { watch() } }
  private var target: Destination? { didSet { watch() } }
  private var generation = 0
  func applicationDidFinishLaunching(_ note: Notification) {
    // Only one process may own the Globe action and the microphone shortcut.
    if let id = Bundle.main.bundleIdentifier,
      NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
        $0.processIdentifier != getpid() && !$0.isTerminated
      })
    {
      NSApp.terminate(nil)
      return
    }
    globe.recover()
    signal(SIGTERM, SIG_IGN)
    termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    termination?.setEventHandler { NSApp.terminate(nil) }
    termination?.resume()
    do {
      guard try Setup.load() else {
        NSApp.terminate(nil)
        return
      }
    } catch {
      let alert = NSAlert()
      alert.messageText = "Ink couldn’t load its language."
      alert.informativeText =
        "The language file is missing or damaged. Install Ink again, or open it with the original Setup folder beside it. \(error.localizedDescription)"
      alert.runModal()
      NSApp.terminate(nil)
      return
    }
    NSApp.setActivationPolicy(.accessory)
    installMenu()
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.isOpaque = false
    panel.backgroundColor = .clear
    // Set by hand, or macOS lets clicks through wherever the window is transparent: all but the thin line.
    panel.ignoresMouseEvents = false
    panel.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
    button.setAccessibilityElement(true)
    button.setAccessibilityRole(.button)
    button.toolTip =
      "Hold Fn to dictate · Double Fn or Fn + Space for hands-free · Right-click for options"
    button.options = { [weak self] in self?.guiding == false ? self?.makeMenu() : nil }
    button.tap = { [weak self] in
      guard let self else { return }
      if case .copied = button.state { reset() } else { event(INK_CLICK) }
    }
    if let screen = NSScreen.main { panel.setFrameOrigin(screen.visibleFrame.origin) }
    panel.contentView = button
    button.watchCorner()
    button.show(.ready)
    keys.handle = { [weak self] input in DispatchQueue.main.async { self?.event(input) } }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(refreshAccess),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
      AVCaptureDevice.requestAccess(for: .audio) { _ in
        DispatchQueue.main.async { self.prepareAccess() }
      }
    } else {
      prepareAccess()
    }
  }
  private var accessTimer: Timer?
  private func prepareAccess() {
    if !AXIsProcessTrusted() {
      let options =
        [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
      _ = AXIsProcessTrustedWithOptions(options)
      awaitAccess()
    } else {
      refreshAccess()
    }
  }
  private func awaitAccess() {
    guard accessTimer == nil else { return }
    var checks = 0
    accessTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
      checks += 1
      self?.refreshAccess()
      if checks >= 120 {
        timer.invalidate()
        self?.accessTimer = nil
      }
    }
  }
  private func installShortcut() -> Bool {
    if keys.tap != nil { return keys.revive() }
    guard keys.install() else { return false }
    if !globe.acquire() { message("Set Globe to Do Nothing in Keyboard") }
    return true
  }
  @objc private func refreshAccess() {
    guard AXIsProcessTrusted() else { return }
    let waiting = accessTimer != nil
    if installShortcut() {
      accessTimer?.invalidate()
      accessTimer = nil
      if waiting && speech == nil && target == nil { message("Ready · Hold Fn") }
    }
  }
  private func settings(_ pane: String) {
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)
    {
      NSWorkspace.shared.open(url)
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    // Opening Ink again is what you do when you can't find it. The bar alone is easy to miss.
    if free {
      button.reveal()
      if !AXIsProcessTrusted() { awaitAccess() }
      openGuide()
    }
    return false
  }
  func message(_ text: String) {
    generation += 1
    let id = generation
    button.show(.error(text))
    DispatchQueue.main.asyncAfter(deadline: .now() + max(2.5, Double(text.count) * 0.08)) {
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
    let action = Int(ink_event(UInt8(input)))
    if action == INK_NONE && input == INK_HANDS_FREE { button.refreshMode() }
    switch action {
    case INK_START:
      generation += 1
      guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
        reset("Allow Ink under Microphone")
        settings("Microphone")
        return
      }
      guard AXIsProcessTrusted() else {
        reset("Allow Ink under Accessibility")
        awaitAccess()
        settings("Accessibility")
        return
      }
      if !installShortcut() && input != INK_CLICK {
        reset("Shortcut unavailable")
        return
      }
      let destination = Target.current()
      if case .secure = destination {
        reset("Private field")
        return
      }
      target = destination
      let mic = Speech()
      speech = mic
      mic.meter = { [weak self, weak mic] value in
        if let mic, self?.speech === mic { self?.button.receive(value) }
      }
      mic.failed = { [weak self, weak mic] in
        // Keep what was said until then.
        if let mic, self?.speech === mic { self?.event(INK_CLICK) }
      }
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
      mic.stop(cancel: false) { [self] text in
        guard self.generation == id else { return }
        guard let text else {
          self.reset("Dictation failed")
          return
        }
        guard !text.isEmpty else {
          self.reset(mic.broken ? "Microphone disconnected" : "No speech heard")
          return
        }
        self.reset()
        let ticket = self.generation
        let fallback = { [weak self] in
          guard let self, self.generation == ticket else { return }
          if case .secure = Target.current() {
            self.message("Private field")
            return
          }
          guard Target.copy(text) else {
            self.message("Clipboard unavailable")
            return
          }
          self.button.show(.copied(String(text.prefix(280))))
          DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            if self.generation == ticket { self.button.show(.ready) }
          }
        }
        guard case .editor(let editor) = field, editor.insert(text, typed: keys.typed, unread: fallback)
        else {
          fallback()
          return
        }
        if mic.broken { self.message("Microphone disconnected") }
      }
    case INK_CANCEL:
      speech?.stop(cancel: true) { _ in }
      reset()
    default: break
    }
  }
}
extension Ink: NSMenuDelegate {
  func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }
}
let app = NSApplication.shared
let delegate = Ink()
app.delegate = delegate
app.run()
