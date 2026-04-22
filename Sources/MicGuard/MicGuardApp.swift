import SwiftUI
import AppKit
import UserNotifications

@main
struct MicGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // App runs as an accessory (menu bar only), so no visible scenes are needed.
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
        return false
    }

    // MARK: - Notifications

    private func postSwitchNotification(from: AudioDevice, to: AudioDevice) {
        let content = UNMutableNotificationContent()
        content.title = "MicGuard"
        content.body = String(
            localized: "Mic \(from.name) ignored → switched to \(to.name)",
            bundle: .module
        )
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
        let intro = String(
            localized: "MicGuard can automatically blacklist the following mics so the system won't set them as default input:",
            bundle: .module
        )
        let list = candidates
            .map { "• \($0.name) (\($0.transportLabel))" }
            .joined(separator: "\n")
        let alert = NSAlert()
        alert.messageText = String(localized: "Blacklist detected Bluetooth mics?", bundle: .module)
        alert.informativeText = "\(intro)\n\n\(list)"
        alert.addButton(withTitle: String(localized: "Blacklist", bundle: .module))
        alert.addButton(withTitle: String(localized: "Later", bundle: .module))
        if alert.runModal() == .alertFirstButtonReturn {
            for device in candidates {
                preferences.setBlacklisted(true, uid: device.uid)
            }
        }
        audioManager.evaluateProtection()
    }
}
