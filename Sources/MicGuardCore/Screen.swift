import CoreAudio

public struct Style {
    public let enabled: Bool
    public init(enabled: Bool) { self.enabled = enabled }
    private func wrap(_ text: String, _ code: String) -> String { enabled ? "\u{1B}[\(code)m\(text)\u{1B}[0m" : text }
    public func bold(_ text: String) -> String { wrap(text, "1") }
    public func dim(_ text: String) -> String { wrap(text, "2") }
    public func green(_ text: String) -> String { wrap(text, "32") }
    public func yellow(_ text: String) -> String { wrap(text, "33") }
    public func red(_ text: String) -> String { wrap(text, "31") }
}

public func kind(of device: Device) -> String {
    if device.bluetooth { return "Bluetooth" }
    switch device.transport {
    case kAudioDeviceTransportTypeBuiltIn: return "built-in"
    case kAudioDeviceTransportTypeUSB: return "USB"
    case kAudioDeviceTransportTypeVirtual: return "virtual"
    case kAudioDeviceTransportTypeAggregate: return "aggregate"
    case kAudioDeviceTransportTypeContinuityCaptureWired, kAudioDeviceTransportTypeContinuityCaptureWireless: return "iPhone"
    default: return "other"
    }
}

public func roles(of device: Device, config: Config, active: AudioDeviceID) -> [String] {
    var result: [String] = []
    if device.id == active { result.append("in use") }
    if device.uid == config.primary { result.append("primary") }
    if let index = config.fallbacks.firstIndex(of: device.uid) { result.append("fallback \(index + 1)") }
    if result.isEmpty, device.bluetooth { result.append("never selected") }
    return result
}

/// One line per device, followed by configured devices that are not connected.
public func microphoneLines(_ devices: [Device], config: Config, active: AudioDeviceID, style: Style) -> [String] {
    func pad(_ text: String, _ width: Int) -> String { text + String(repeating: " ", count: max(0, width - text.count)) }
    let nameWidth = devices.map(\.name.count).max() ?? 0
    let kindWidth = devices.map { kind(of: $0).count }.max() ?? 0
    var lines = devices.map { d -> String in
        let isActive = d.id == active, name = pad(d.name, nameWidth)
        let marker = isActive ? (d.bluetooth ? style.yellow("●") : style.green("●")) : " "
        let role = roles(of: d, config: config, active: active).joined(separator: ", ")
        return "\(marker) \(isActive ? style.bold(name) : name)  \(style.dim(pad(kind(of: d), kindWidth)))\(role.isEmpty ? "" : "  " + role)"
    }
    let connected = Set(devices.map(\.uid))
    if let primary = config.primary, !connected.contains(primary) { lines.append(style.dim("  \(config.name(of: primary))  primary, not connected")) }
    for (index, uid) in config.fallbacks.enumerated() where !connected.contains(uid) && uid != config.primary {
        lines.append(style.dim("  \(config.name(of: uid))  fallback \(index + 1), not connected"))
    }
    return lines
}

public func protectionLine(locked: Bool, agentLoaded: Bool, pausedUntil: String? = nil, style: Style) -> String {
    switch (locked, agentLoaded) {
    case (true, true):
        if let pausedUntil { return style.yellow("Protection is paused until \(pausedUntil)") }
        return style.green("Protection is on")
    case (true, false): return style.yellow("Protection is on, but the background agent is not running. Choose 1 to start it.")
    case (false, _): return style.red("Protection is off")
    }
}
