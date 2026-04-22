import SwiftUI
import AppKit

struct PreferencesView: View {

    @Bindable var audioManager: AudioDeviceManager
    @Bindable var preferences: PreferencesStore

    @State private var launchAtLogin: Bool = false

    var body: some View {
        Form {
            Section("Général") {
                Toggle("Activer la protection automatique", isOn: $preferences.protectionEnabled)
                Toggle("Lancer au démarrage", isOn: Binding(
                    get: { preferences.launchAtLogin },
                    set: { preferences.launchAtLogin = $0; launchAtLogin = $0 }
                ))
            }

            Section {
                HStack(spacing: 12) {
                    Button("Rafraîchir la liste") { audioManager.refreshDevices() }
                    Button("Suggérer des micros à blacklister") { runBlacklistSuggestion() }
                    Spacer()
                    if let preferredUID = preferences.preferredDeviceUID,
                       let name = preferences.knownDevices[preferredUID] {
                        Label("Préféré : \(name)", systemImage: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Micros détectés (historique)") {
                if knownList.isEmpty {
                    Text("Aucun micro détecté pour le moment.")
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
                    Text(entry.isConnected ? "Connecté" : "Non connecté")
                    if let transport = entry.transport {
                        Text("•")
                        Text(transport)
                    }
                    if entry.uid == preferences.preferredDeviceUID {
                        Text("•")
                        Text("préféré").foregroundStyle(Color.accentColor)
                    }
                    if entry.uid == audioManager.currentDefaultDeviceUID {
                        Text("•")
                        Text("actif").foregroundStyle(.green)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Blacklisté", isOn: Binding(
                get: { preferences.isBlacklisted(uid: entry.uid) },
                set: { preferences.setBlacklisted($0, uid: entry.uid); audioManager.evaluateProtection() }
            ))
            .toggleStyle(.switch)
            .labelsHidden()

            Menu {
                Button("Oublier ce micro", role: .destructive) {
                    preferences.forgetKnownDevice(uid: entry.uid)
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
            alert.messageText = "Aucune suggestion"
            alert.informativeText = "MicGuard n'a identifié aucun micro supplémentaire à blacklister."
            alert.runModal()
            return
        }
        let alert = NSAlert()
        alert.messageText = "Blacklister ces micros ?"
        alert.informativeText = candidates.map { "• \($0.name) (\($0.transportLabel))" }
            .joined(separator: "\n")
        alert.addButton(withTitle: "Blacklister")
        alert.addButton(withTitle: "Annuler")
        if alert.runModal() == .alertFirstButtonReturn {
            for device in candidates {
                preferences.setBlacklisted(true, uid: device.uid)
            }
            audioManager.evaluateProtection()
        }
    }
}
