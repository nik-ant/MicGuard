import CoreAudio
import XCTest
@testable import MicGuardCore

final class ScreenTests: XCTestCase {
    let mac = Device(id: 1, uid: "mac", name: "Mac", transport: kAudioDeviceTransportTypeBuiltIn)
    let beats = Device(id: 2, uid: "beats", name: "Beats", transport: kAudioDeviceTransportTypeBluetooth)
    let plain = Style(enabled: false)

    func testMicrophoneLinesShowRolesAndAlign() {
        let config = Config(primary: "mac", fallbacks: ["gone"])
        XCTAssertEqual(microphoneLines([mac, beats], config: config, active: 1, style: plain), [
            "● Mac    built-in   in use, primary",
            "  Beats  Bluetooth  never selected",
            "  gone  fallback 1, not connected",
        ])
    }

    func testDisconnectedPrimaryIsShown() {
        XCTAssertEqual(microphoneLines([], config: Config(primary: "gone"), active: 0, style: plain), ["  gone  primary, not connected"])
    }

    func testDisconnectedMicrophonesUseRememberedNames() {
        let config = Config(primary: "gone", fallbacks: ["lost", "unnamed"], names: ["gone": "Desk Mic", "lost": "Webcam"])
        XCTAssertEqual(microphoneLines([], config: config, active: 0, style: plain), [
            "  Desk Mic  primary, not connected",
            "  Webcam  fallback 1, not connected",
            "  unnamed  fallback 2, not connected",
        ])
    }

    func testProtectionLineReportsStoppedAgent() {
        XCTAssertEqual(protectionLine(locked: true, agentLoaded: true, style: plain), "Protection is on")
        XCTAssertTrue(protectionLine(locked: true, agentLoaded: false, style: plain).contains("not running"))
        XCTAssertEqual(protectionLine(locked: false, agentLoaded: true, style: plain), "Protection is off")
        XCTAssertEqual(protectionLine(locked: true, agentLoaded: true, pausedUntil: "14:30", style: plain), "Protection is paused until 14:30")
        XCTAssertTrue(protectionLine(locked: true, agentLoaded: false, pausedUntil: "14:30", style: plain).contains("not running"))
    }

    func testEmbeddedIconMatchesProjectIcon() throws {
        let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = try String(contentsOf: project.appendingPathComponent("assets/icon.svg"), encoding: .utf8)
        XCTAssertEqual(iconSVG, file.trimmingCharacters(in: .newlines))
    }

    func testColorsOnlyWhenEnabled() {
        XCTAssertEqual(plain.green("x"), "x")
        XCTAssertEqual(Style(enabled: true).green("x"), "\u{1B}[32mx\u{1B}[0m")
    }
}
