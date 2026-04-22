import Foundation
import CoreAudio

enum AudioSystem {

    static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    private static func globalAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    static func defaultInputDeviceID() -> AudioObjectID? {
        var id: AudioObjectID = 0
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = globalAddress(kAudioHardwarePropertyDefaultInputDevice)
        let status = AudioObjectGetPropertyData(systemObject, &addr, 0, nil, &size, &id)
        guard status == noErr, id != 0 else { return nil }
        return id
    }

    @discardableResult
    static func setDefaultInputDevice(_ id: AudioObjectID) -> Bool {
        var deviceID = id
        var addr = globalAddress(kAudioHardwarePropertyDefaultInputDevice)
        let status = AudioObjectSetPropertyData(
            systemObject,
            &addr,
            0,
            nil,
            UInt32(MemoryLayout<AudioObjectID>.size),
            &deviceID
        )
        return status == noErr
    }

    static func allDeviceIDs() -> [AudioObjectID] {
        var addr = globalAddress(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(systemObject, &addr, 0, nil, &size) == noErr, size > 0 else {
            return []
        }
        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var ids = [AudioObjectID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(systemObject, &addr, 0, nil, &size, &ids) == noErr else {
            return []
        }
        return ids
    }

    static func hasInputStreams(_ id: AudioObjectID) -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr else { return false }
        return size > 0
    }

    static func uid(for id: AudioObjectID) -> String? {
        cfStringProperty(deviceID: id, selector: kAudioDevicePropertyDeviceUID)
    }

    static func name(for id: AudioObjectID) -> String? {
        cfStringProperty(deviceID: id, selector: kAudioDevicePropertyDeviceNameCFString)
    }

    static func transportType(for id: AudioObjectID) -> UInt32? {
        var addr = globalAddress(kAudioDevicePropertyTransportType)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func cfStringProperty(deviceID: AudioObjectID, selector: AudioObjectPropertySelector) -> String? {
        var addr = globalAddress(selector)
        var result: CFString? = nil
        var size = UInt32(MemoryLayout<CFString?>.size)
        let status = withUnsafeMutablePointer(to: &result) { ptr in
            AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, ptr)
        }
        guard status == noErr, let cfStr = result else { return nil }
        return cfStr as String
    }
}
