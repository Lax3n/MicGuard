import Foundation
import Observation
import ServiceManagement

@Observable
final class PreferencesStore {

    @ObservationIgnored private let defaults: UserDefaults

    private enum Keys {
        static let blacklistedUIDs = "micguard.blacklistedUIDs"
        static let knownDevices = "micguard.knownDevices"
        static let preferredUID = "micguard.preferredDeviceUID"
        static let protectionEnabled = "micguard.protectionEnabled"
        static let firstLaunchSuggestionDone = "micguard.firstLaunchSuggestionDone"
    }

    var blacklistedUIDs: Set<String> {
        didSet { defaults.set(Array(blacklistedUIDs), forKey: Keys.blacklistedUIDs) }
    }

    var knownDevices: [String: String] {
        didSet { defaults.set(knownDevices, forKey: Keys.knownDevices) }
    }

    var preferredDeviceUID: String? {
        didSet { defaults.set(preferredDeviceUID, forKey: Keys.preferredUID) }
    }

    var protectionEnabled: Bool {
        didSet { defaults.set(protectionEnabled, forKey: Keys.protectionEnabled) }
    }

    var firstLaunchSuggestionDone: Bool {
        didSet { defaults.set(firstLaunchSuggestionDone, forKey: Keys.firstLaunchSuggestionDone) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.blacklistedUIDs = Set(defaults.stringArray(forKey: Keys.blacklistedUIDs) ?? [])
        self.knownDevices = (defaults.dictionary(forKey: Keys.knownDevices) as? [String: String]) ?? [:]
        self.preferredDeviceUID = defaults.string(forKey: Keys.preferredUID)
        self.protectionEnabled = (defaults.object(forKey: Keys.protectionEnabled) as? Bool) ?? true
        self.firstLaunchSuggestionDone = defaults.bool(forKey: Keys.firstLaunchSuggestionDone)
    }

    func isBlacklisted(uid: String) -> Bool {
        blacklistedUIDs.contains(uid)
    }

    func toggleBlacklist(uid: String) {
        var current = blacklistedUIDs
        if current.contains(uid) {
            current.remove(uid)
        } else {
            current.insert(uid)
        }
        blacklistedUIDs = current
    }

    func setBlacklisted(_ blacklisted: Bool, uid: String) {
        var current = blacklistedUIDs
        if blacklisted {
            current.insert(uid)
        } else {
            current.remove(uid)
        }
        blacklistedUIDs = current
    }

    func recordKnownDevice(uid: String, name: String) {
        if knownDevices[uid] != name {
            var next = knownDevices
            next[uid] = name
            knownDevices = next
        }
    }

    func forgetKnownDevice(uid: String) {
        var next = knownDevices
        next.removeValue(forKey: uid)
        knownDevices = next
        setBlacklisted(false, uid: uid)
        if preferredDeviceUID == uid { preferredDeviceUID = nil }
    }

    // MARK: - Launch at login

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                NSLog("MicGuard SMAppService error: \(error.localizedDescription)")
            }
        }
    }
}
