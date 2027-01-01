import AppKit
import Foundation
import CoreAudio
import Darwin
import MicGuardCore

func check(_ status: OSStatus) throws { if status != noErr { throw Failure("CoreAudio error: \(status)") } }
let system = AudioObjectID(kAudioObjectSystemObject)
func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}
func scalar(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, initial: UInt32) throws -> UInt32 {
    var a = address(selector, scope), value = initial, size = UInt32(MemoryLayout<UInt32>.size)
    try check(AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value)); return value
}
func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) throws -> String {
    var a = address(selector)
    var value: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout.size(ofValue: value))
    try check(AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value))
    guard let value else { throw Failure("Missing CoreAudio string") }
    return value.takeUnretainedValue() as String
}
func devices() throws -> [Device] {
    var a = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
    try check(AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size))
    guard size > 0 else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    try ids.withUnsafeMutableBytes { try check(AudioObjectGetPropertyData(system, &a, 0, nil, &size, $0.baseAddress!)) }
    return ids.compactMap { id in
        do {
            var stream = address(kAudioDevicePropertyStreamConfiguration, kAudioDevicePropertyScopeInput), bytes: UInt32 = 0
            try check(AudioObjectGetPropertyDataSize(id, &stream, 0, nil, &bytes))
            let buffer = UnsafeMutableRawPointer.allocate(byteCount: max(Int(bytes), MemoryLayout<AudioBufferList>.size), alignment: MemoryLayout<AudioBufferList>.alignment)
            defer { buffer.deallocate() }
            try check(AudioObjectGetPropertyData(id, &stream, 0, nil, &bytes, buffer))
            guard isSelectableInput(
                hasChannels: UnsafeMutableAudioBufferListPointer(buffer.assumingMemoryBound(to: AudioBufferList.self)).contains { $0.mNumberChannels > 0 },
                alive: try scalar(id, kAudioDevicePropertyDeviceIsAlive, initial: 0) != 0,
                canBeDefault: try? scalar(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, kAudioDevicePropertyScopeInput, initial: 0)
            ) else { return nil }
            return try Device(id: id, uid: string(id, kAudioDevicePropertyDeviceUID), name: string(id, kAudioObjectPropertyName), transport: scalar(id, kAudioDevicePropertyTransportType, initial: UInt32(0)))
        } catch { return nil } // A device may disappear during enumeration.
    }.sorted { $0.uid < $1.uid }
}
func current() throws -> AudioDeviceID { try scalar(system, kAudioHardwarePropertyDefaultInputDevice, initial: AudioDeviceID(0)) }
func select(_ device: Device) throws {
    if try current() == device.id { return }
    var a = address(kAudioHardwarePropertyDefaultInputDevice), id = device.id
    try check(AudioObjectSetPropertyData(system, &a, 0, nil, UInt32(MemoryLayout.size(ofValue: id)), &id))
}
let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/MicGuard")
let configURL = root.appendingPathComponent("config.json")
let invalidConfigURL = root.appendingPathComponent("config.invalid.json")
func load() throws -> Config { try Config.load(from: configURL) }
func save(_ config: Config) throws {
    var config = config
    config.rememberNames((try? devices()) ?? [])
    try config.save(to: configURL)
}
/// Picks up new names from the agent. Settings are read again right before writing so that a change
/// made elsewhere in the meantime is not overwritten.
func refreshNames(_ available: [Device]) throws {
    let before = try load()
    var after = before; after.rememberNames(available)
    if after != before { try after.save(to: configURL) }
}
let home = FileManager.default.homeDirectoryForCurrentUser
let installedURL = home.appendingPathComponent(".local/bin/micguard")
let logURL = home.appendingPathComponent("Library/Logs/MicGuard.log")
func log(_ message: String) {
    trimLog(at: logURL)
    fputs("\(ISO8601DateFormatter().string(from: Date())) micguard: \(message)\n", stderr)
}
func runningExecutable() throws -> URL {
    // argv[0] is only a bare name when launched through PATH, so it cannot be used here.
    guard let url = Bundle.main.executableURL?.resolvingSymlinksInPath() else { throw Failure("Cannot locate executable") }
    return url
}
let version = "0.1.0"
let label = "local.micguard.agent"
let domain = "gui/\(getuid())"
let plistURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist")
@discardableResult func launchctl(_ arguments: [String], allowFailure: Bool = false) throws -> Int32 {
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/launchctl"); p.arguments = arguments
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    try p.run(); p.waitUntilExit()
    if p.terminationStatus != 0 && !allowFailure { throw Failure("launchctl \(arguments.joined(separator: " ")) failed (\(p.terminationStatus))") }; return p.terminationStatus
}
func running() -> Bool { (try? launchctl(["print", "\(domain)/\(label)"], allowFailure: true)) == 0 }
func install() throws {
    let source = try runningExecutable()
    let agent = agentExecutable(running: source, installed: installedURL)
    if agent.needsCopy { try installCopy(of: source, to: installedURL) }
    guard FileManager.default.isExecutableFile(atPath: agent.path) else { throw Failure("Executable not found: \(agent.path)") }
    try FileManager.default.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    let plist: [String: Any] = ["Label": label, "ProgramArguments": [agent.path, "daemon"], "RunAtLoad": true, "KeepAlive": true, "ThrottleInterval": 10, "ProcessType": "Interactive", "StandardErrorPath": logURL.path]
    let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    try data.write(to: plistURL, options: .atomic)
    try launchctl(["bootout", "\(domain)/\(label)"], allowFailure: true)
    try launchctl(["bootstrap", domain, plistURL.path])
    do {
        try installNotificationApp(from: source)
        if (try? load())?.notifications ?? true { notify("") }
    } catch { fputs("micguard: Notifications will appear under Script Editor: \(error)\n", stderr) }
}
let stopURL = root.appendingPathComponent("stop-request")
func removeIfPresent(_ url: URL) throws {
    if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
}
func stopApplication() throws {
    // Disable protection even when the agent was started manually.
    var (c, setAside) = try Config.loadOrSetAside(from: configURL, backup: invalidConfigURL)
    if setAside { print("Settings were unreadable and have been reset. The old file is kept at \(invalidConfigURL.path)") }
    c.locked = false; try save(c)
    try Data().write(to: stopURL, options: .atomic)
    if running() { try launchctl(["bootout", "\(domain)/\(label)"]) }
    try removeIfPresent(plistURL) // Prevent a restart at the next login.
    let fd = open(root.appendingPathComponent("daemon.lock").path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
    guard fd >= 0 else { throw Failure("Cannot check daemon shutdown") }
    defer { close(fd) }
    let deadline = Date().addingTimeInterval(8)
    while flock(fd, LOCK_EX | LOCK_NB) != 0 {
        guard Date() < deadline else { throw Failure("Daemon has not stopped; try again before uninstalling") }
        usleep(100_000)
    }
    print("MicGuard stopped. Login startup disabled; microphone settings kept.")
}
func uninstallApplication() throws -> Bool {
    let executable = try runningExecutable()
    let prefix = homebrewPrefix(of: executable)
    // A source build runs the agent from a copy, so remove that as well.
    var binaries = [executable]
    if executable.path != installedURL.path, FileManager.default.fileExists(atPath: installedURL.path) { binaries.append(installedURL) }
    print("This will stop MicGuard, disable login startup, and delete its settings.")
    if prefix != nil { print("The Homebrew micguard package will also be uninstalled.") }
    else { print("Executables to delete: \(binaries.map(\.path).joined(separator: ", "))\nProject source files and the launcher will be kept.") }
    print("Type DELETE to uninstall (anything else cancels): ", terminator: ""); fflush(stdout)
    guard readLine() == "DELETE" else { print("Uninstall cancelled."); return false }
    try stopApplication()
    // Delete only known application data, never an entire project directory.
    for name in ["config.json", "config.invalid.json", "stop-request", "daemon.lock"] { try removeIfPresent(root.appendingPathComponent(name)) }
    try removeIfPresent(logURL)
    try removeNotificationApp()
    if (try FileManager.default.contentsOfDirectory(atPath: root.path)).isEmpty { try FileManager.default.removeItem(at: root) }
    if let prefix {
        let brew = prefix.appendingPathComponent("bin/brew")
        let process = Process(); process.executableURL = brew; process.arguments = ["uninstall", "micguard"]
        try process.run(); process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure("Settings removed, but Homebrew uninstall failed. Run brew uninstall micguard.") }
    } else { for url in binaries { try removeIfPresent(url) } }
    print("MicGuard uninstalled.")
    return true
}
func daemon() throws {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let fd = open(root.appendingPathComponent("daemon.lock").path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
    guard fd >= 0 else { throw Failure("Cannot open daemon lock") }
    guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { close(fd); throw Failure("Daemon already running") }
    defer { close(fd) }
    try removeIfPresent(stopURL)
    let queue = DispatchQueue(label: "local.micguard.audio")
    var pending: DispatchWorkItem?
    var lastError: String?
    var previousTarget: String?
    var wasPaused = false
    var throttle = NotificationThrottle()
    func announce(_ message: String, _ config: Config) {
        if config.notifications, throttle.allows(message, at: Date()) { notify(message) }
    }
    let protect: () -> Void = {
        do {
            let config = try load()
            guard config.locked else { previousTarget = nil; wasPaused = false; return }
            if let end = config.activePause(at: Date()) {
                if !wasPaused { log("Paused until \(timeText(end))") }
                previousTarget = nil; wasPaused = true; return
            }
            // Resuming by hand clears pausedUntil; an expired pause leaves it set.
            let pauseEnded = wasPaused && config.pausedUntil != nil
            if wasPaused { log(pauseEnded ? "Pause ended" : "Resumed"); wasPaused = false }
            let available = try devices()
            try? refreshNames(available) // Names are only for display, so a failure must not stop protection.
            guard let target = resolve(config, available) else {
                let message = "No safe input available; waiting for reconnection"
                if message != lastError { announce("No suitable microphone is connected.", config) }
                previousTarget = nil
                throw Failure(message)
            }
            let switched = try current() != target.id
            if switched { try select(target); log("Switched input to \(target.name)") }
            if let message = announcement(target: target, config: config, previousTarget: previousTarget, switched: switched, pauseEnded: pauseEnded) { announce(message, config) }
            previousTarget = target.uid
            lastError = nil
        } catch {
            let message = String(describing: error)
            if message != lastError { log(message); lastError = message }
        }
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    var icon: StatusIcon?
    let enforce: () -> Void = {
        if FileManager.default.fileExists(atPath: stopURL.path) { exit(0) }
        protect()
        let config = try? load()
        let state = IconState(config: config, problem: lastError != nil, now: Date())
        DispatchQueue.main.async { icon?.update(state, visible: config?.menuBarIcon ?? true) }
    }
    icon = MainActor.assumeIsolated { StatusIcon(queue: queue, recheck: enforce) }
    let listener: AudioObjectPropertyListenerBlock = { _, _ in
        pending?.cancel()
        let work = DispatchWorkItem(block: enforce); pending = work
        queue.asyncAfter(deadline: .now() + .milliseconds(250), execute: work)
    }
    for selector in [kAudioHardwarePropertyDefaultInputDevice, kAudioHardwarePropertyDevices] {
        var a = address(selector)
        try check(AudioObjectAddPropertyListenerBlock(system, &a, queue, listener))
    }
    // Low-frequency recovery also reloads configuration and handles sleep/CoreAudio restarts.
    let timer = DispatchSource.makeTimerSource(queue: queue)
    timer.schedule(deadline: .now(), repeating: .seconds(5), leeway: .seconds(1)); timer.setEventHandler(handler: enforce); timer.resume()
    log("Daemon started")
    app.run()
}
func timeText(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.timeStyle = .short
    formatter.dateStyle = Calendar.current.isDateInToday(date) ? .none : .short
    return formatter.string(from: date)
}
func pauseProtection(_ duration: String) throws -> String {
    let seconds = try parseDuration(duration)
    var c = try load()
    guard c.locked else { throw Failure("Protection is off, so there is nothing to pause") }
    let end = Date().addingTimeInterval(seconds)
    c.pausedUntil = end; try save(c)
    return "Paused until \(timeText(end)). Choose any microphone in System Settings > Sound."
}
func resumeProtection() throws -> String {
    var c = try load()
    guard c.activePause(at: Date()) != nil else { throw Failure("Protection is not paused") }
    c.pausedUntil = nil; try save(c)
    guard let target = resolve(c, try devices()) else { return "Protection resumed. Waiting for a suitable microphone." }
    try select(target)
    return "Protection resumed: \(target.name)"
}
func setNotifications(_ enabled: Bool) throws -> String {
    var c = try load(); c.notifications = enabled; try save(c)
    guard enabled else { return "Notifications are off" }
    notify("Notifications are on.")
    return "Notifications are on. If no test notification appears, allow them for MicGuard in System Settings > Notifications."
}
func setMenuBarIcon(_ visible: Bool) throws -> String {
    var c = try load(); c.menuBarIcon = visible; try save(c)
    return "Menu bar icon is \(visible ? "on" : "off"). The change appears within a few seconds while the agent is running."
}
/// `prepare` runs after the microphone is selected and before protection is saved as on.
@discardableResult func turnProtectionOn(prepare: () throws -> Void = {}) throws -> Device {
    var c = try load()
    guard let d = resolve(c, try devices()) else { throw Failure("No built-in or USB microphone found. Choose another one explicitly in the menu or with 'micguard set'") }
    if c.primary == nil { c.primary = d.uid }
    try select(d)
    try prepare(); c.locked = true; c.pausedUntil = nil; try save(c)
    return d
}
func enableProtection() throws {
    let d = try turnProtectionOn(prepare: install)
    print("Protection is on: \(d.name). You can close this window.")
}
let style = Style(enabled: isatty(STDOUT_FILENO) != 0 && ProcessInfo.processInfo.environment["NO_COLOR"] == nil && ProcessInfo.processInfo.environment["TERM"] != "dumb")
func showLog() throws {
    let text = FileManager.default.fileExists(atPath: logURL.path) ? String(decoding: try Data(contentsOf: logURL), as: UTF8.self) : ""
    print(text.isEmpty ? "No messages yet: \(logURL.path)" : text.split(separator: "\n").suffix(50).joined(separator: "\n"))
}
/// Returns nil when input has ended.
func ask(_ prompt: String) -> String? {
    print(prompt, terminator: ""); fflush(stdout)
    return readLine()?.trimmingCharacters(in: .whitespaces)
}
/// Returns the chosen index, or nil if cancelled.
func pick(_ title: String, _ options: [String]) throws -> Int? {
    print("\n\(style.bold(title))")
    for (index, option) in options.enumerated() { print("  \(index + 1)  \(option)") }
    guard let answer = ask("Number (Enter to cancel): "), !answer.isEmpty, answer != "0" else { return nil }
    guard let number = Int(answer), options.indices.contains(number - 1) else { throw Failure("There is no option \(answer)") }
    return number - 1
}
func menu() {
    func done(_ message: String) { print("\(style.green("✓")) \(message)") }
    while true {
        // Keep stop/uninstall accessible even if settings or CoreAudio are unavailable.
        var problems: [String] = []
        func attempt<T>(_ fallback: T, _ body: () throws -> T) -> T {
            do { return try body() } catch { problems.append("\(error)"); return fallback }
        }
        let c = attempt(Config(), load), available = attempt([], devices), active = attempt(0, current)
        let protected = c.locked && running(), pause = c.activePause(at: Date())
        print("\n\(style.bold("MicGuard"))  \(protectionLine(locked: c.locked, agentLoaded: protected, pausedUntil: pause.map(timeText), style: style))\n")
        let lines = microphoneLines(available, config: c, active: active, style: style)
        for line in lines.isEmpty ? ["  No microphones found"] : lines { print(line) }
        for problem in problems { print("\(style.red("✗")) \(problem)") }
        print("""

          1  \(protected ? "Turn protection off" : "Turn protection on")
          2  Choose primary microphone and turn protection on
          3  Add fallback microphone
          4  Remove fallback microphone
          5  Show recent activity
          p  \(pause == nil ? "Pause protection" : "Resume protection now")
          n  Turn notifications \(c.notifications ? "off" : "on")
          i  Turn menu bar icon \(c.menuBarIcon ? "off" : "on")
          6  Stop MicGuard and disable login startup
          7  Uninstall
          0  Close menu\(protected ? " (protection keeps running)" : "")

        """)
        guard let choice = ask("Choice (Enter to refresh): ") else { return }
        do {
            switch choice {
            case "": continue
            case "0": return
            case "1":
                if protected { var updated = try load(); updated.locked = false; try save(updated); done("Protection is off. Your microphone choices are kept.") }
                else { try enableProtection() }
            case "2", "3":
                let options = available.filter { !$0.bluetooth && (choice == "2" || ($0.uid != c.primary && !c.fallbacks.contains($0.uid))) }
                guard !options.isEmpty else { throw Failure(choice == "2" ? "Connect a non-Bluetooth microphone first" : "No other non-Bluetooth microphones to add") }
                guard let index = try pick(choice == "2" ? "Primary microphone" : "Add fallback", options.map { "\($0.name)  \(style.dim(kind(of: $0)))" }) else { continue }
                var updated = try load()
                if choice == "2" {
                    updated.primary = options[index].uid
                    updated.fallbacks.removeAll { $0 == options[index].uid }
                    try save(updated); try enableProtection()
                } else {
                    updated.fallbacks.append(options[index].uid)
                    try save(updated); done("Fallback added: \(options[index].name)")
                }
            case "4":
                guard !c.fallbacks.isEmpty else { throw Failure("No fallback microphones are set") }
                let names = c.fallbacks.map { uid in available.first(where: { $0.uid == uid })?.name ?? "\(c.name(of: uid)) (not connected)" }
                guard let index = try pick("Remove fallback", names) else { continue }
                var updated = try load(); updated.fallbacks.removeAll { $0 == c.fallbacks[index] }
                try save(updated); done("Fallback removed: \(names[index])")
            case "5": print(""); try showLog()
            case "p", "P":
                if pause != nil { done(try resumeProtection()); continue }
                guard c.locked else { throw Failure("Protection is off, so there is nothing to pause") }
                guard let duration = ask("Pause for how long? Examples: 30m, 2h (Enter for 1h, 0 to cancel): "), duration != "0" else { continue }
                done(try pauseProtection(duration.isEmpty ? "1h" : duration))
            case "n", "N": done(try setNotifications(!c.notifications))
            case "i", "I": done(try setMenuBarIcon(!c.menuBarIcon))
            case "6": try stopApplication(); return
            case "7": if try uninstallApplication() { return }
            default: throw Failure("There is no option \(choice)")
            }
        } catch { print("\(style.red("✗")) \(error)") }
    }
}
let help = """
MicGuard — keep the system input on a non-Bluetooth microphone
Usage:
  micguard                         Open the interactive menu
  micguard menu
  micguard list
  micguard set <UID|ID|exact name>
  micguard fallback add <UID|ID|exact name>
  micguard fallback remove <UID>
  micguard fallback clear
  micguard lock | unlock | status
  micguard pause [30m|2h]          Pause protection (default 1h, up to 24h)
  micguard resume                  End the pause now
  micguard notifications on | off
  micguard icon on | off           Show or hide the menu bar icon
  micguard logs                    Show recent agent messages
  micguard stop
  micguard uninstall                 Requires typing DELETE
  micguard service install | uninstall
  micguard daemon
  micguard --help | --version

lock enables protection and installs a user launchd agent at login.
unlock disables protection; the idle agent remains installed.
stop shuts down the daemon and disables login startup, keeping settings.
uninstall also removes settings and the executable (or Homebrew package).
Fallback order: primary, configured fallbacks, built-in, USB.
Other inputs (virtual devices, iPhone) are used only if you choose them.
"""
do {
    let args = Array(CommandLine.arguments.dropFirst())
    let command = args.first ?? (isatty(STDIN_FILENO) != 0 ? "menu" : "--help")
    func require(_ count: Int) throws { if args.count != count { throw Failure("Invalid arguments. Run micguard --help") } }
    switch command {
    case "menu":
        if !args.isEmpty { try require(1) }; menu()
    case "--help", "help":
        if !args.isEmpty { try require(1) }; print(help)
    case "--version": try require(1); print(version)
    case "list":
        try require(1); let active = try current()
        for d in try devices() { print("\(d.id == active ? "*" : " ") \(d.id)\t\(d.name)\t\(d.bluetooth ? "Bluetooth" : "non-Bluetooth")\t\(d.uid)") }
    case "set":
        try require(2); let d = try match(args[1], devices())
        guard !d.bluetooth else { throw Failure("Choose a non-Bluetooth microphone") }
        var c = try load(); c.primary = d.uid; try save(c); try select(d); print("Primary: \(d.name)")
    case "fallback":
        guard args.count >= 2 else { throw Failure("Missing fallback action") }
        var c = try load()
        switch args[1] {
        case "add":
            try require(3); let d = try match(args[2], devices()); guard !d.bluetooth else { throw Failure("Bluetooth fallback is not allowed") }
            if !c.fallbacks.contains(d.uid) { c.fallbacks.append(d.uid) }
        case "remove": try require(3); c.fallbacks.removeAll { $0 == args[2] }
        case "clear": try require(2); c.fallbacks = []
        default: throw Failure("Unknown fallback action")
        }
        try save(c); print("Fallbacks: \(c.fallbacks.joined(separator: ", "))")
    case "lock":
        try require(1); try enableProtection()
    case "unlock": try require(1); var c = try load(); c.locked = false; try save(c); print("Unlocked")
    case "pause":
        if args.count != 1 { try require(2) }
        print(try pauseProtection(args.count == 2 ? args[1] : "1h"))
    case "resume": try require(1); print(try resumeProtection())
    case "notifications":
        try require(2)
        guard ["on", "off"].contains(args[1]) else { throw Failure("Use 'micguard notifications on' or 'off'") }
        print(try setNotifications(args[1] == "on"))
    case "icon":
        try require(2)
        guard ["on", "off"].contains(args[1]) else { throw Failure("Use 'micguard icon on' or 'off'") }
        print(try setMenuBarIcon(args[1] == "on"))
    case "logs":
        try require(1); try showLog()
    case "stop": try require(1); try stopApplication()
    case "uninstall": try require(1); _ = try uninstallApplication()
    case "status":
        try require(1); let c = try load(), available = try devices(), active = try current()
        print("Protection: \(c.locked ? "enabled" : "disabled")\nPaused until: \(c.activePause(at: Date()).map(timeText) ?? "not paused")\nNotifications: \(c.notifications ? "on" : "off")\nAgent: \(running() ? "loaded" : "not loaded")\nCurrent: \(available.first(where: { $0.id == active })?.name ?? "unavailable")\nPrimary UID: \(c.primary ?? "unset")\nFallback UIDs: \(c.fallbacks.joined(separator: ", "))\nResolved: \(resolve(c, available)?.name ?? "no safe input")")
    case "service":
        try require(2)
        switch args[1] {
        case "install": try install(); print("Launch agent installed")
        case "uninstall":
            var c = try load(); c.locked = false; try save(c)
            if running() { try launchctl(["bootout", "\(domain)/\(label)"]) }
            if FileManager.default.fileExists(atPath: plistURL.path) { try FileManager.default.removeItem(at: plistURL) }; print("Launch agent removed")
        default: throw Failure("Unknown service action")
        }
    case "notify": try require(2); sendNotification(args[1]) // Used by the notification app.
    case "daemon": try require(1); try daemon()
    default: throw Failure("Unknown command: \(command). Run micguard --help")
    }
} catch { fputs("micguard: \(error)\n", stderr); exit(1) }
