import Foundation

extension Config {
    /// The end of the current pause, or nil when protection is off or not paused.
    public func activePause(at now: Date) -> Date? {
        guard locked, let pausedUntil, pausedUntil > now else { return nil }
        return pausedUntil
    }
}

/// Accepts "30m", "2h" or a plain number of minutes, from one minute to 24 hours.
public func parseDuration(_ text: String) throws -> TimeInterval {
    let value = text.lowercased()
    let unit: Double = value.hasSuffix("h") ? 3600 : 60
    let digits = value.hasSuffix("h") || value.hasSuffix("m") ? String(value.dropLast()) : value
    guard let number = Int(digits), number > 0, Double(number) * unit <= 86_400 else {
        throw Failure("Invalid duration: \(text). Use minutes or hours, such as 30m or 2h, up to 24h")
    }
    return Double(number) * unit
}

/// The notification for a completed check, or nil if nothing worth reporting happened.
public func announcement(target: Device, config: Config, previousTarget: String?, switched: Bool, pauseEnded: Bool) -> String? {
    if pauseEnded { return "Pause ended. Using \(target.name)." }
    if let primary = config.primary, target.uid != primary {
        let changed = previousTarget != nil && previousTarget != target.uid
        return switched || changed ? "Primary microphone is not available. Using \(target.name)." : nil
    }
    return switched ? "Microphone switched back to \(target.name)." : nil
}

/// Suppresses repeats, for example when another application keeps changing the input.
public struct NotificationThrottle {
    private var sent: [String: Date] = [:]
    private let interval: TimeInterval
    public init(interval: TimeInterval = 60) { self.interval = interval }
    public mutating func allows(_ message: String, at now: Date) -> Bool {
        sent = sent.filter { now.timeIntervalSince($0.value) < interval }
        guard sent[message] == nil else { return false }
        sent[message] = now
        return true
    }
}
