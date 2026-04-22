import SwiftUI
import AppKit

struct PreferencesView: View {

    @Bindable var audioManager: AudioDeviceManager
    @Bindable var preferences: PreferencesStore

    var body: some View {
        Form {
            Section(header: Text("General", bundle: .module)) {
                Toggle(isOn: $preferences.protectionEnabled) {
                    Text("Enable automatic protection", bundle: .module)
                }
                Toggle(isOn: Binding(
                    get: { preferences.launchAtLogin },
                    set: { preferences.launchAtLogin = $0 }
                )) {
                    Text("Launch at login", bundle: .module)
                }
            }

            Section {
                HStack(spacing: 12) {
                    Button {
                        audioManager.refreshDevices()
                    } label: {
                        Text("Refresh list", bundle: .module)
                    }
                    Button {
                        runBlacklistSuggestion()
                    } label: {
                        Text("Suggest mics to blacklist", bundle: .module)
                    }
                    Spacer()
                    if let preferredUID = preferences.preferredDeviceUID,
                       let name = preferences.knownDevices[preferredUID] {
                        Label(
                            String(localized: "Preferred: \(name)", bundle: .module),
                            systemImage: "star.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }

            Section(header: Text("Detected mics (history)", bundle: .module)) {
                if knownList.isEmpty {
                    Text("No mic detected yet.", bundle: .module)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(knownList, id: \.uid) { entry in
                        deviceRow(entry)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 540, minHeight: 480)
    }

    // MARK: - Rows

    private func deviceRow(_ entry: KnownEntry) -> some View {
        HStack(spacing: 10) {
            Image(systemName: entry.isConnected ? "mic.fill" : "mic.slash")
                .foregroundStyle(entry.isConnected ? Color.accentColor : .secondary)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.body)
                HStack(spacing: 6) {
                    Text(entry.isConnected ? "Connected" : "Not connected", bundle: .module)
                    if let transport = entry.transport {
                        Text("•")
                        Text(transport)
                    }
                    if entry.uid == preferences.preferredDeviceUID {
                        Text("•")
                        Text("preferred", bundle: .module).foregroundStyle(Color.accentColor)
                    }
                    if entry.uid == audioManager.currentDefaultDeviceUID {
                        Text("•")
                        Text("active", bundle: .module).foregroundStyle(.green)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(isOn: Binding(
                get: { preferences.isBlacklisted(uid: entry.uid) },
                set: {
                    preferences.setBlacklisted($0, uid: entry.uid)
                    audioManager.evaluateProtection()
                }
            )) {
                Text("Blacklisted", bundle: .module)
            }
            .toggleStyle(.switch)
            .labelsHidden()

            Menu {
                Button(role: .destructive) {
                    preferences.forgetKnownDevice(uid: entry.uid)
                } label: {
                    Text("Forget this mic", bundle: .module)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.vertical, 2)
    }

    // MARK: - Known devices aggregation

    private struct KnownEntry: Hashable {
        let uid: String
        let name: String
        let isConnected: Bool
        let transport: String?
    }

    private var knownList: [KnownEntry] {
        let connected = Dictionary(uniqueKeysWithValues: audioManager.inputDevices.map { ($0.uid, $0) })
        return preferences.knownDevices
            .map { uid, name in
                KnownEntry(
                    uid: uid,
                    name: connected[uid]?.name ?? name,
                    isConnected: connected[uid] != nil,
                    transport: connected[uid]?.transportLabel
                )
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - Suggestions

    private func runBlacklistSuggestion() {
        let candidates = audioManager.suggestedBlacklistCandidates()
        guard !candidates.isEmpty else {
            let alert = NSAlert()
            alert.messageText = String(localized: "No suggestion", bundle: .module)
            alert.informativeText = String(
                localized: "MicGuard didn't identify any additional mics to blacklist.",
                bundle: .module
            )
            alert.addButton(withTitle: String(localized: "Cancel", bundle: .module))
            alert.runModal()
            return
        }
        let alert = NSAlert()
        alert.messageText = String(localized: "Blacklist these mics?", bundle: .module)
        alert.informativeText = candidates
            .map { "• \($0.name) (\($0.transportLabel))" }
            .joined(separator: "\n")
        alert.addButton(withTitle: String(localized: "Blacklist", bundle: .module))
        alert.addButton(withTitle: String(localized: "Cancel", bundle: .module))
        if alert.runModal() == .alertFirstButtonReturn {
            for device in candidates {
                preferences.setBlacklisted(true, uid: device.uid)
            }
            audioManager.evaluateProtection()
        }
    }
}
