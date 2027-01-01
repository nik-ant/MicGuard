import CoreAudio

public struct Failure: Error, CustomStringConvertible {
    public let description: String
    public init(_ message: String) { description = message }
}

public struct Device {
    public let id: AudioDeviceID, uid: String, name: String, transport: UInt32
    public init(id: AudioDeviceID, uid: String, name: String, transport: UInt32) {
        self.id = id; self.uid = uid; self.name = name; self.transport = transport
    }
    public var bluetooth: Bool { transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE }
}

/// Whether macOS can use a device as the system input. `canBeDefault` is nil if the device does not say.
public func isSelectableInput(hasChannels: Bool, alive: Bool, canBeDefault: UInt32?) -> Bool {
    hasChannels && alive && canBeDefault != 0
}

/// Explicitly chosen devices come first, in order. Without one, only built-in and USB inputs are
/// picked: virtual devices and iPhone microphones are used only when the user has chosen them.
public func resolve(_ config: Config, _ available: [Device]) -> Device? {
    let safe = available.filter { !$0.bluetooth }
    for uid in [config.primary].compactMap({ $0 }) + config.fallbacks {
        if let d = safe.first(where: { $0.uid == uid }) { return d }
    }
    return safe.first(where: { $0.transport == kAudioDeviceTransportTypeBuiltIn })
        ?? safe.first(where: { $0.transport == kAudioDeviceTransportTypeUSB })
}

public func match(_ query: String, _ available: [Device]) throws -> Device {
    if let d = available.first(where: { $0.uid == query }) { return d }
    let matches = available.filter { $0.name == query || String($0.id) == query }
    guard matches.count == 1 else { throw Failure("Device missing or ambiguous: \(query). Use a UID from 'micguard list'.") }
    return matches[0]
}
