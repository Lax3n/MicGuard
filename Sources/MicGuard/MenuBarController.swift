import AppKit
import SwiftUI

final class MenuBarController: NSObject, NSMenuDelegate {

    private let statusItem: NSStatusItem
    private let audioManager: AudioDeviceManager
    private let preferences: PreferencesStore
    private var preferencesWindow: NSWindow?

    init(audioManager: AudioDeviceManager, preferences: PreferencesStore) {
        self.audioManager = audioManager
        self.preferences = preferences
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
    }

    private func configure() {
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "mic.fill",
                accessibilityDescription: "MicGuard"
            )
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        audioManager.refreshDevices()
        menu.removeAllItems()
        buildMenu(menu)
    }

    private func buildMenu(_ menu: NSMenu) {
        // Header: active mic
        if let current = audioManager.currentDefaultDevice {
            let isBlocked = preferences.isBlacklisted(uid: current.uid)
            let title = String(localized: "Active mic: \(current.name)", bundle: .module)
            let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            header.isEnabled = false
            if isBlocked {
                header.image = NSImage(
                    systemSymbolName: "exclamationmark.triangle.fill",
                    accessibilityDescription: nil
                )
            }
            menu.addItem(header)
        } else {
            let header = NSMenuItem(
                title: String(localized: "No mic detected", bundle: .module),
                action: nil,
                keyEquivalent: ""
            )
            header.isEnabled = false
            menu.addItem(header)
        }

        menu.addItem(.separator())

        addSection(
            title: String(localized: "Allowed", bundle: .module),
            devices: audioManager.allowedDevices,
            menu: menu
        )

        let blocked = audioManager.blacklistedConnectedDevices
        if !blocked.isEmpty {
            menu.addItem(.separator())
            addSection(
                title: String(localized: "Blacklisted", bundle: .module),
                devices: blocked,
                menu: menu
            )
        }

        menu.addItem(.separator())

        let protectionItem = NSMenuItem(
            title: String(localized: "Automatic protection", bundle: .module),
            action: #selector(toggleProtection),
            keyEquivalent: ""
        )
        protectionItem.target = self
        protectionItem.state = preferences.protectionEnabled ? .on : .off
        menu.addItem(protectionItem)

        let refreshItem = NSMenuItem(
            title: String(localized: "Refresh", bundle: .module),
            action: #selector(refresh),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        let prefsItem = NSMenuItem(
            title: String(localized: "Preferences…", bundle: .module),
            action: #selector(openPreferences),
            keyEquivalent: ","
        )
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: String(localized: "Quit MicGuard", bundle: .module),
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func addSection(title: String, devices: [AudioDevice], menu: NSMenu) {
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        if devices.isEmpty {
            let empty = NSMenuItem(
                title: String(localized: "   (none)", bundle: .module),
                action: nil,
                keyEquivalent: ""
            )
            empty.isEnabled = false
            menu.addItem(empty)
            return
        }

        let currentUID = audioManager.currentDefaultDeviceUID
        for device in devices {
            // Primary item: select the device
            let item = DeviceMenuItem(
                title: "   \(device.name)",
                action: #selector(selectDevice(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.device = device
            item.state = (device.uid == currentUID) ? .on : .off
            item.toolTip = String(localized: "Transport: \(device.transportLabel)", bundle: .module)
            menu.addItem(item)

            // Alternate (Option-held): toggle blacklist
            let altTitle = preferences.isBlacklisted(uid: device.uid)
                ? String(localized: "   \(device.name) — remove from blacklist", bundle: .module)
                : String(localized: "   \(device.name) — add to blacklist", bundle: .module)
            let alt = DeviceMenuItem(
                title: altTitle,
                action: #selector(toggleBlacklist(_:)),
                keyEquivalent: ""
            )
            alt.target = self
            alt.device = device
            alt.isAlternate = true
            alt.keyEquivalentModifierMask = [.option]
            menu.addItem(alt)
        }
    }

    // MARK: - Actions

    @objc private func selectDevice(_ sender: DeviceMenuItem) {
        guard let device = sender.device else { return }
        audioManager.selectDevice(device)
    }

    @objc private func toggleBlacklist(_ sender: DeviceMenuItem) {
        guard let device = sender.device else { return }
        preferences.toggleBlacklist(uid: device.uid)
        audioManager.evaluateProtection()
    }

    @objc private func toggleProtection() {
        preferences.protectionEnabled.toggle()
        audioManager.evaluateProtection()
    }

    @objc private func refresh() {
        audioManager.refreshDevices()
    }

    @objc private func openPreferences() {
        if let window = preferencesWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let view = PreferencesView(audioManager: audioManager, preferences: preferences)
        let host = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: host)
        window.title = String(localized: "MicGuard Preferences", bundle: .module)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 580, height: 520))
        window.isReleasedWhenClosed = false
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        preferencesWindow = window
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

private final class DeviceMenuItem: NSMenuItem {
    var device: AudioDevice?
}
