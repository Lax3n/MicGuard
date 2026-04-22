import SwiftUI
import AppKit
import UserNotifications

@main
struct MicGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // App runs as an accessory (menu bar only), so no visible scenes are needed.
        // A Settings scene is intentionally omitted; preferences are shown via the menu bar.
        Settings { EmptyView() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {

    private var preferences: PreferencesStore!
    private var audioManager: AudioDeviceManager!
    private var menuBarController: MenuBarController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        preferences = PreferencesStore()
        audioManager = AudioDeviceManager(preferences: preferences)
        menuBarController = MenuBarController(audioManager: audioManager, preferences: preferences)

        audioManager.onAutomaticSwitch = { [weak self] from, to in
            self?.postSwitchNotification(from: from, to: to)
        }

        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }

        if !preferences.firstLaunchSuggestionDone {
            preferences.firstLaunchSuggestionDone = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.presentFirstLaunchSuggestion()
            }
        } else {
            audioManager.evaluateProtection()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Menu bar app: nothing to do here.
        return false
    }

    // MARK: - Notifications

    private func postSwitchNotification(from: AudioDevice, to: AudioDevice) {
        let content = UNMutableNotificationContent()
        content.title = "MicGuard"
        content.body = "Micro \(from.name) ignoré → basculé vers \(to.name)"
        content.sound = nil
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner])
    }

    // MARK: - First launch suggestion

    private func presentFirstLaunchSuggestion() {
        let candidates = audioManager.suggestedBlacklistCandidates()
        guard !candidates.isEmpty else {
            audioManager.evaluateProtection()
            return
        }
        let alert = NSAlert()
        alert.messageText = "Blacklister les micros Bluetooth détectés ?"
        alert.informativeText = "MicGuard peut blacklister automatiquement les micros suivants "
            + "afin que le système n'en fasse pas son entrée par défaut :\n\n"
            + candidates.map { "• \($0.name) (\($0.transportLabel))" }.joined(separator: "\n")
        alert.addButton(withTitle: "Blacklister")
        alert.addButton(withTitle: "Plus tard")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            for device in candidates {
                preferences.setBlacklisted(true, uid: device.uid)
            }
        }
        audioManager.evaluateProtection()
    }
}
