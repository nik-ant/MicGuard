import Foundation

public struct Config: Codable, Equatable {
    public var primary: String?
    public var fallbacks: [String]
    public var locked: Bool
    public var pausedUntil: Date?
    public var notifications: Bool
    public var menuBarIcon: Bool
    /// Last known names of the chosen microphones by UID, for showing them while disconnected.
    public var names: [String: String]

    public init(primary: String? = nil, fallbacks: [String] = [], locked: Bool = false, pausedUntil: Date? = nil, notifications: Bool = true, menuBarIcon: Bool = true, names: [String: String] = [:]) {
        self.primary = primary; self.fallbacks = fallbacks; self.locked = locked
        self.pausedUntil = pausedUntil; self.notifications = notifications; self.menuBarIcon = menuBarIcon
        self.names = names
    }

    // Missing keys get defaults, so adding a setting does not invalidate existing files.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        primary = try c.decodeIfPresent(String.self, forKey: .primary)
        fallbacks = try c.decodeIfPresent([String].self, forKey: .fallbacks) ?? []
        locked = try c.decodeIfPresent(Bool.self, forKey: .locked) ?? false
        pausedUntil = try c.decodeIfPresent(Date.self, forKey: .pausedUntil)
        notifications = try c.decodeIfPresent(Bool.self, forKey: .notifications) ?? true
        menuBarIcon = try c.decodeIfPresent(Bool.self, forKey: .menuBarIcon) ?? true
        names = try c.decodeIfPresent([String: String].self, forKey: .names) ?? [:]
    }

    /// Updates the names of chosen microphones that are connected and forgets those no longer chosen.
    public mutating func rememberNames(_ devices: [Device]) {
        let chosen = Set([primary].compactMap { $0 } + fallbacks)
        names = names.filter { chosen.contains($0.key) }
        for device in devices where chosen.contains(device.uid) && !device.name.isEmpty { names[device.uid] = device.name }
    }

    public func name(of uid: String) -> String { names[uid] ?? uid }

    public static func load(from url: URL) throws -> Config {
        guard FileManager.default.fileExists(atPath: url.path) else { return Config() }
        do { return try JSONDecoder().decode(Config.self, from: Data(contentsOf: url)) }
        catch { throw Failure("Cannot read settings at \(url.path): \(error)") }
    }

    /// Loads settings, moving an unreadable file to `backup` instead of letting a later save overwrite it.
    public static func loadOrSetAside(from url: URL, backup: URL) throws -> (config: Config, setAside: Bool) {
        do { return (try load(from: url), false) }
        catch {
            if FileManager.default.fileExists(atPath: backup.path) { try FileManager.default.removeItem(at: backup) }
            try FileManager.default.moveItem(at: url, to: backup)
            return (Config(), true)
        }
    }

    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
