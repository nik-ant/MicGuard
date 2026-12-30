import CoreAudio
import XCTest
@testable import MicGuardCore

final class PauseTests: XCTestCase {
    let now = Date(timeIntervalSinceReferenceDate: 1000)
    let mac = Device(id: 1, uid: "mac", name: "Mac", transport: kAudioDeviceTransportTypeBuiltIn)
    let usb = Device(id: 2, uid: "usb", name: "USB", transport: kAudioDeviceTransportTypeUSB)

    func testPauseExpiresAndNeedsProtection() {
        let end = now.addingTimeInterval(60)
        XCTAssertEqual(Config(locked: true, pausedUntil: end).activePause(at: now), end)
        XCTAssertNil(Config(locked: true, pausedUntil: end).activePause(at: end))
        XCTAssertNil(Config(locked: false, pausedUntil: end).activePause(at: now))
        XCTAssertNil(Config(locked: true).activePause(at: now))
    }

    func testDurations() throws {
        for (text, seconds) in [("30m", 1800.0), ("2h", 7200), ("45", 2700), ("1H", 3600), ("24h", 86_400)] {
            XCTAssertEqual(try parseDuration(text), seconds, text)
        }
        for text in ["", "0", "-5m", "h", "1.5h", "25h", "1441m", "soon", "9223372036854775807h"] {
            XCTAssertThrowsError(try parseDuration(text), text)
        }
    }

    func testAnnouncements() {
        let config = Config(primary: "usb", locked: true)
        func text(_ target: Device, _ previous: String?, _ switched: Bool, ended: Bool = false) -> String? {
            announcement(target: target, config: config, previousTarget: previous, switched: switched, pauseEnded: ended)
        }
        XCTAssertNil(text(usb, "usb", false))
        XCTAssertEqual(text(usb, "usb", true), "Microphone switched back to USB.")
        // macOS may already have moved to the fallback, so no switch was needed.
        XCTAssertEqual(text(mac, "usb", false), "Primary microphone is not available. Using Mac.")
        XCTAssertNil(text(mac, "mac", false))
        XCTAssertNil(text(mac, nil, false))
        XCTAssertEqual(text(usb, nil, true, ended: true), "Pause ended. Using USB.")
    }

    func testThrottleSuppressesOnlyRecentRepeats() {
        var throttle = NotificationThrottle(interval: 60)
        XCTAssertTrue(throttle.allows("a", at: now))
        XCTAssertFalse(throttle.allows("a", at: now.addingTimeInterval(59)))
        XCTAssertTrue(throttle.allows("b", at: now.addingTimeInterval(59)))
        XCTAssertTrue(throttle.allows("a", at: now.addingTimeInterval(60)))
    }
}
