import Foundation
import CoreAudio

struct AudioDevice: Identifiable, Hashable {
    let id: AudioObjectID
    let uid: String
    let name: String
    let transportType: UInt32?

    var isBluetooth: Bool {
        guard let t = transportType else { return false }
        return t == kAudioDeviceTransportTypeBluetooth
            || t == kAudioDeviceTransportTypeBluetoothLE
    }

    var isBuiltIn: Bool {
        transportType == kAudioDeviceTransportTypeBuiltIn
    }

    var isExternalWired: Bool {
        guard let t = transportType else { return false }
        return t == kAudioDeviceTransportTypeUSB
            || t == kAudioDeviceTransportTypeThunderbolt
            || t == kAudioDeviceTransportTypeFireWire
            || t == kAudioDeviceTransportTypeAVB
    }

    var transportLabel: String {
        guard let t = transportType else { return "Inconnu" }
        switch t {
        case kAudioDeviceTransportTypeBuiltIn:      return "Intégré"
        case kAudioDeviceTransportTypeUSB:          return "USB"
        case kAudioDeviceTransportTypeBluetooth:    return "Bluetooth"
        case kAudioDeviceTransportTypeBluetoothLE:  return "Bluetooth LE"
        case kAudioDeviceTransportTypeAggregate:    return "Aggregate"
        case kAudioDeviceTransportTypeVirtual:      return "Virtuel"
        case kAudioDeviceTransportTypeThunderbolt:  return "Thunderbolt"
        case kAudioDeviceTransportTypeHDMI:         return "HDMI"
        case kAudioDeviceTransportTypeDisplayPort:  return "DisplayPort"
        case kAudioDeviceTransportTypeAirPlay:      return "AirPlay"
        case kAudioDeviceTransportTypeAVB:          return "AVB"
        case kAudioDeviceTransportTypeFireWire:     return "FireWire"
        default:                                    return "Autre"
        }
    }

    func matchesBlacklistHeuristic() -> Bool {
        if isBluetooth { return true }
        let lower = name.lowercased()
        let patterns = ["airpods", "beats", "bluetooth", "headphones", "headset", "écouteurs", "casque"]
        return patterns.contains { lower.contains($0) }
    }
}
