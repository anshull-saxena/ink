import Cocoa

// WindowServer runs the standalone Globe action before a session event tap.
// The system input-source service must be notified; a defaults write alone is cached.
final class GlobeAction {
  typealias Read = @convention(c) () -> Int32
  typealias Write = @convention(c) (Int32) -> Void
  private static let api: (read: Read, write: Write)? = {
    guard let carbon = dlopen("/System/Library/Frameworks/Carbon.framework/Carbon", RTLD_LAZY),
          let read = dlsym(carbon, "TISGetFnUsageType"),
          let write = dlsym(carbon, "TISUpdateFnUsageType") else { return nil }
    return (unsafeBitCast(read, to: Read.self), unsafeBitCast(write, to: Write.self))
  }()
  private let domain = "com.apple.HIToolbox" as CFString
  private let key = "AppleFnUsageType" as CFString
  private let marker = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("in.cleanseal.ink/globe.json")
  private struct Prior: Codable { let value: Int32; let implicit: Bool }
  private var owned: Prior?

  func recover() {
    guard let data = try? Data(contentsOf: marker),
          let old = try? JSONDecoder().decode(Prior.self, from: data),
          (1...3).contains(old.value) else { return }
    owned = old
    restore()
  }
  func acquire() -> Bool {
    guard let api = Self.api else { return false }
    let current = api.read()
    guard current != 0 else { return true }
    guard owned == nil, (1...3).contains(current) else { return false }
    CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    let old = Prior(value: current, implicit: CFPreferencesCopyValue(key, domain,
                        kCFPreferencesCurrentUser, kCFPreferencesAnyHost) == nil)
    do { try JSONEncoder().encode(old).write(to: marker, options: .atomic) }
    catch { return false }
    owned = old
    api.write(0)
    return api.read() == 0
  }
  func restore() {
    guard let old = owned, let api = Self.api else { return }
    // Leave any newer choice made by the user alone.
    if api.read() == 0 {
      api.write(old.value)
      if api.read() != old.value { return }
      if old.implicit {
        CFPreferencesSetValue(key, nil, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
      }
    }
    owned = nil
    try? FileManager.default.removeItem(at: marker)
  }
}
