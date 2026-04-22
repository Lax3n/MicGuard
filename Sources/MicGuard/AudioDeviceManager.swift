import Foundation
import Observation
import CoreAudio
import UserNotifications

@Observable
final class AudioDeviceManager {

    private(set) var inputDevices: [AudioDevice] = []
    private(set) var currentDefaultDeviceUID: String?

    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private var userOverrideUID: String?
    @ObservationIgnored private var isProgrammaticSwitch = false
    @ObservationIgnored var onAutomaticSwitch: ((_ from: AudioDevice, _ to: AudioDevice) -> Void)?

    init(preferences: PreferencesStore) {
        self.preferences = preferences
        refreshDevices()
        installListeners()
    }

    // MARK: - Public API

    var currentDefaultDevice: AudioDevice? {
        guard let uid = currentDefaultDeviceUID else { return nil }
        return inputDevices.first { $0.uid == uid }
    }

    var allowedDevices: [AudioDevice] {
        inputDevices.filter { !preferences.isBlacklisted(uid: $0.uid) }
    }

    var blacklistedConnectedDevices: [AudioDevice] {
        inputDevices.filter { preferences.isBlacklisted(uid: $0.uid) }
    }

    func refreshDevices() {
        var devices: [AudioDevice] = []
        for id in AudioSystem.allDeviceIDs() {
            guard AudioSystem.hasInputStreams(id) else { continue }
            guard let uid = AudioSystem.uid(for: id),
                  let name = AudioSystem.name(for: id) else { continue }
            let transport = AudioSystem.transportType(for: id)
            let device = AudioDevice(id: id, uid: uid, name: name, transportType: transport)
            devices.append(device)
            preferences.recordKnownDevice(uid: uid, name: name)
        }
        inputDevices = devices.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        if let defaultID = AudioSystem.defaultInputDeviceID(),
           let uid = AudioSystem.uid(for: defaultID) {
            currentDefaultDeviceUID = uid
        } else {
            currentDefaultDeviceUID = nil
        }
    }

    /// User-initiated selection from the menu. Marks the device as "preferred" if it is allowed.
    /// If the user deliberately picks a blacklisted device we respect that choice and suspend
    /// the protection for that device until the system default changes again.
    func selectDevice(_ device: AudioDevice) {
        if preferences.isBlacklisted(uid: device.uid) {
            userOverrideUID = device.uid
        } else {
            userOverrideUID = nil
            preferences.preferredDeviceUID = device.uid
        }
        isProgrammaticSwitch = true
        AudioSystem.setDefaultInputDevice(device.id)
        currentDefaultDeviceUID = device.uid
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.isProgrammaticSwitch = false
        }
    }

    func suggestedBlacklistCandidates() -> [AudioDevice] {
        inputDevices.filter {
            $0.matchesBlacklistHeuristic() && !preferences.isBlacklisted(uid: $0.uid)
        }
    }

    func evaluateProtection() {
        handleDefaultInputChanged()
    }

    // MARK: - CoreAudio listeners

    private func installListeners() {
        var defaultAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(
            AudioSystem.systemObject,
            &defaultAddr,
            DispatchQueue.main
        ) { [weak self] _, _ in
            self?.handleDefaultInputChanged()
        }

        var devicesAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(
            AudioSystem.systemObject,
            &devicesAddr,
            DispatchQueue.main
        ) { [weak self] _, _ in
            self?.refreshDevices()
        }
    }

    private func handleDefaultInputChanged() {
        refreshDevices()

        guard preferences.protectionEnabled else { return }
        guard !isProgrammaticSwitch else { return }
        guard let current = currentDefaultDevice else { return }

        // If the user just forced a blacklisted device, keep it until the system
        // default moves away from it on its own.
        if let override = userOverrideUID {
            if current.uid == override { return }
            userOverrideUID = nil
        }

        guard preferences.isBlacklisted(uid: current.uid) else { return }
        switchToBestAllowedDevice(blocked: current)
    }

    private func switchToBestAllowedDevice(blocked: AudioDevice) {
        guard let target = pickBestAllowedDevice() else { return }
        guard target.uid != blocked.uid else { return }
        isProgrammaticSwitch = true
        if AudioSystem.setDefaultInputDevice(target.id) {
            currentDefaultDeviceUID = target.uid
            onAutomaticSwitch?(blocked, target)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.isProgrammaticSwitch = false
        }
    }

    private func pickBestAllowedDevice() -> AudioDevice? {
        let allowed = allowedDevices
        if let preferredUID = preferences.preferredDeviceUID,
           let preferred = allowed.first(where: { $0.uid == preferredUID }) {
            return preferred
        }
        if let external = allowed.first(where: { $0.isExternalWired }) {
            return external
        }
        if let builtIn = allowed.first(where: { $0.isBuiltIn }) {
            return builtIn
        }
        return allowed.first
    }
}
