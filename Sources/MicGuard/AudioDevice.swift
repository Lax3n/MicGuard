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
        guard let t = transportType else {
            return String(localized: "Unknown", bundle: .module)
        }
        switch t {
        case kAudioDeviceTransportTypeBuiltIn:      return String(localized: "Built-in", bundle: .module)
        case kAudioDeviceTransportTypeUSB:          return String(localized: "USB", bundle: .module)
        case kAudioDeviceTransportTypeBluetooth:    return String(localized: "Bluetooth", bundle: .module)
        case kAudioDeviceTransportTypeBluetoothLE:  return String(localized: "Bluetooth LE", bundle: .module)
        case kAudioDeviceTransportTypeAggregate:    return String(localized: "Aggregate", bundle: .module)
        case kAudioDeviceTransportTypeVirtual:      return String(localized: "Virtual", bundle: .module)
        case kAudioDeviceTransportTypeThunderbolt:  return String(localized: "Thunderbolt", bundle: .module)
        case kAudioDeviceTransportTypeHDMI:         return String(localized: "HDMI", bundle: .module)
        case kAudioDeviceTransportTypeDisplayPort:  return String(localized: "DisplayPort", bundle: .module)
        case kAudioDeviceTransportTypeAirPlay:      return String(localized: "AirPlay", bundle: .module)
        case kAudioDeviceTransportTypeAVB:          return String(localized: "AVB", bundle: .module)
        case kAudioDeviceTransportTypeFireWire:     return String(localized: "FireWire", bundle: .module)
        default:                                    return String(localized: "Other", bundle: .module)
        }
    }

    func matchesBlacklistHeuristic() -> Bool {
        if isBluetooth { return true }
        let lower = name.lowercased()
        let patterns = ["airpods", "beats", "bluetooth", "headphones", "headset", "écouteurs", "casque"]
        return patterns.contains { lower.contains($0) }
    }
}
