import Foundation
import MicGuardCore
import UserNotifications

/// macOS takes the name and icon of a notification from the app that sends it. This small app
/// holds a copy of the executable and is used only for sending; the agent runs from its usual path.
let notificationAppID = "local.micguard.notifications"
let notificationAppURL = root.appendingPathComponent("MicGuard.app")
private let helperURL = notificationAppURL.appendingPathComponent("Contents/MacOS/micguard")
private let lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

private func run(_ tool: String, _ arguments: [String]) throws {
    let p = Process(); p.executableURL = URL(fileURLWithPath: tool); p.arguments = arguments
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    try p.run(); p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw Failure("\(URL(fileURLWithPath: tool).lastPathComponent) failed (\(p.terminationStatus))") }
}

func installNotificationApp(from executable: URL) throws {
    let files = FileManager.default
    let temporary = root.appendingPathComponent(".MicGuard-\(UUID().uuidString).app")
    defer { try? files.removeItem(at: temporary) }
    let contents = temporary.appendingPathComponent("Contents")
    for name in ["MacOS", "Resources"] { try files.createDirectory(at: contents.appendingPathComponent(name), withIntermediateDirectories: true) }
    guard let icon = appIcon(svg: iconSVG) else { throw Failure("Cannot draw the notification icon") }
    try icon.write(to: contents.appendingPathComponent("Resources/AppIcon.icns"))
    try files.copyItem(at: executable, to: contents.appendingPathComponent("MacOS/micguard"))
    let info: [String: Any] = [
        "CFBundleIdentifier": notificationAppID, "CFBundleName": "MicGuard", "CFBundleDisplayName": "MicGuard",
        "CFBundleExecutable": "micguard", "CFBundleIconFile": "AppIcon", "CFBundlePackageType": "APPL",
        "CFBundleShortVersionString": version, "CFBundleVersion": version, "LSMinimumSystemVersion": "13.0", "LSUIElement": true,
    ]
    try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: contents.appendingPathComponent("Info.plist"))
    try run("/usr/bin/codesign", ["--force", "--sign", "-", temporary.path])
    try removeIfPresent(notificationAppURL)
    try files.moveItem(at: temporary, to: notificationAppURL)
    try run(lsregister, ["-f", notificationAppURL.path])
}

func removeNotificationApp() throws {
    guard FileManager.default.fileExists(atPath: notificationAppURL.path) else { return }
    try? run(lsregister, ["-u", notificationAppURL.path])
    try FileManager.default.removeItem(at: notificationAppURL)
}

/// Starts the helper app without waiting. An empty message only asks for permission.
func notify(_ message: String) {
    guard FileManager.default.isExecutableFile(atPath: helperURL.path) else { notifyWithScript(message); return }
    let p = Process(); p.executableURL = helperURL; p.arguments = ["notify", message]
    p.standardOutput = FileHandle.nullDevice
    do { try p.run() } catch { log("Cannot start the notification app: \(error)"); notifyWithScript(message) }
}

/// Fallback without MicGuard's name and icon; macOS attributes it to Script Editor.
private func notifyWithScript(_ message: String) {
    guard !message.isEmpty else { return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    // The text is passed as an argument, so device names are never interpreted as script.
    p.arguments = ["-e", "on run argv", "-e", "display notification (item 1 of argv) with title \"MicGuard\"", "-e", "end run", message]
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { log("Cannot show notification: \(error)") }
}

/// Runs inside the helper app.
func sendNotification(_ message: String) {
    guard Bundle.main.bundleIdentifier == notificationAppID else { notifyWithScript(message); return }
    let center = UNUserNotificationCenter.current()
    let finished = DispatchSemaphore(value: 0)
    var problem: String?
    center.requestAuthorization(options: [.alert, .sound]) { granted, error in
        if let error {
            // A refusal by the user is also reported as an error; respect it.
            center.getNotificationSettings { settings in
                if settings.authorizationStatus != .denied { problem = "\(error.localizedDescription)" }
                finished.signal()
            }
            return
        }
        guard granted, !message.isEmpty else { finished.signal(); return }
        let content = UNMutableNotificationContent()
        content.title = "MicGuard"; content.body = message
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)) { error in
            problem = error?.localizedDescription
            finished.signal()
        }
    }
    // The first request waits for the user's answer.
    if finished.wait(timeout: .now() + 300) == .timedOut { return }
    if let problem { log("Notification app: \(problem)"); notifyWithScript(message) }
}
