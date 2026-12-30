import CoreAudio
import Foundation

public enum IconState: Equatable {
    case on, off, paused, problem

    public init(config: Config?, problem: Bool, now: Date) {
        guard let config else { self = .problem; return }
        if !config.locked { self = .off }
        else if config.activePause(at: now) != nil { self = .paused }
        else { self = problem ? .problem : .on }
    }

    public var symbol: String {
        switch self {
        case .on: return "mic.fill"
        case .off: return "mic"
        case .paused: return "pause.circle"
        case .problem: return "exclamationmark.triangle"
        }
    }

    public var summary: String {
        switch self {
        case .on: return "Protection is on"
        case .off: return "Protection is off"
        case .paused: return "Protection is paused"
        case .problem: return "Protection needs attention"
        }
    }
}

public enum MenuAction: Equatable, Sendable {
    case choosePrimary(String), borrow(String)
    case turnOn, turnOff, pause(minutes: Int), resume
    case setNotifications(Bool), openLog, quit
}

public struct MenuEntry: Equatable {
    public var title: String
    public var action: MenuAction?
    public var checked = false
    public var children: [MenuEntry] = []
    public var isSeparator = false
    public init(_ title: String, _ action: MenuAction? = nil, checked: Bool = false, children: [MenuEntry] = []) {
        self.title = title; self.action = action; self.checked = checked; self.children = children
    }
    public static var separator: MenuEntry { var entry = MenuEntry(""); entry.isSeparator = true; return entry }
}

public func menuEntries(_ devices: [Device], config: Config, active: AudioDeviceID, state: IconState, now: Date, timeText: (Date) -> String) -> [MenuEntry] {
    let pause = config.activePause(at: now)
    var entries = [MenuEntry(pause.map { "Protection is paused until \(timeText($0))" } ?? state.summary)]
    if let current = devices.first(where: { $0.id == active }) { entries.append(MenuEntry("In use: \(current.name)")) }

    entries += [.separator, MenuEntry("Primary Microphone")]
    let safe = devices.filter { !$0.bluetooth }
    entries += safe.map { MenuEntry($0.name, .choosePrimary($0.uid), checked: $0.uid == config.primary) }
    if safe.isEmpty { entries.append(MenuEntry("No suitable microphones")) }

    // Using a headset needs a pause, otherwise protection would switch straight back.
    let headsets = devices.filter { $0.bluetooth && $0.id != active }
    if !headsets.isEmpty {
        entries.append(.separator)
        let suffix = config.locked && pause == nil ? " for 1 Hour" : ""
        entries += headsets.map { MenuEntry("Use \($0.name)\(suffix)", .borrow($0.uid)) }
    }

    entries.append(.separator)
    if pause != nil { entries.append(MenuEntry("Resume Protection", .resume)) }
    else if config.locked {
        entries.append(MenuEntry("Pause Protection", children: [
            MenuEntry("30 Minutes", .pause(minutes: 30)), MenuEntry("1 Hour", .pause(minutes: 60)),
            MenuEntry("2 Hours", .pause(minutes: 120)), MenuEntry("4 Hours", .pause(minutes: 240)),
        ]))
    }
    entries.append(config.locked ? MenuEntry("Turn Protection Off", .turnOff) : MenuEntry("Turn Protection On", .turnOn))
    entries += [
        .separator,
        MenuEntry("Notifications", .setNotifications(!config.notifications), checked: config.notifications),
        MenuEntry("Open Log", .openLog),
        .separator,
        MenuEntry("Quit MicGuard…", .quit),
    ]
    return entries
}
