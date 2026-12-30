import CoreAudio
import XCTest
@testable import MicGuardCore

final class StatusMenuTests: XCTestCase {
    let now = Date(timeIntervalSinceReferenceDate: 1000)
    var later: Date { now.addingTimeInterval(60) }
    let mac = Device(id: 1, uid: "mac", name: "Mac", transport: kAudioDeviceTransportTypeBuiltIn)
    let beats = Device(id: 2, uid: "beats", name: "Beats", transport: kAudioDeviceTransportTypeBluetooth)

    func entries(_ config: Config, active: AudioDeviceID = 1) -> [MenuEntry] {
        menuEntries([mac, beats], config: config, active: active, state: IconState(config: config, problem: false, now: now), now: now) { _ in "14:30" }
    }
    func actions(_ entries: [MenuEntry]) -> [MenuAction] { entries.compactMap(\.action) }

    func testIconState() {
        XCTAssertEqual(IconState(config: Config(locked: true), problem: false, now: now), .on)
        XCTAssertEqual(IconState(config: Config(locked: true), problem: true, now: now), .problem)
        XCTAssertEqual(IconState(config: nil, problem: false, now: now), .problem)
        XCTAssertEqual(IconState(config: Config(), problem: true, now: now), .off)
        XCTAssertEqual(IconState(config: Config(locked: true, pausedUntil: later), problem: true, now: now), .paused)
        XCTAssertEqual(IconState(config: Config(locked: true, pausedUntil: now), problem: false, now: now), .on)
    }

    func testMenuWhenOn() {
        let menu = entries(Config(primary: "mac", locked: true))
        XCTAssertEqual(menu[0], MenuEntry("Protection is on"))
        XCTAssertEqual(menu[1], MenuEntry("In use: Mac"))
        XCTAssertTrue(menu.contains(MenuEntry("Mac", .choosePrimary("mac"), checked: true)))
        XCTAssertTrue(menu.contains(MenuEntry("Use Beats for 1 Hour", .borrow("beats"))))
        XCTAssertEqual(menu.first { $0.title == "Pause Protection" }?.children.compactMap(\.action),
                       [30, 60, 120, 240].map { .pause(minutes: $0) })
        XCTAssertTrue(actions(menu).contains(.turnOff))
        XCTAssertFalse(actions(menu).contains(.resume))
    }

    func testMenuWhenPausedAndUsingHeadset() {
        let menu = entries(Config(primary: "mac", locked: true, pausedUntil: later), active: 2)
        XCTAssertEqual(menu[0].title, "Protection is paused until 14:30")
        XCTAssertTrue(actions(menu).contains(.resume))
        XCTAssertFalse(actions(menu).contains(.borrow("beats")))
        XCTAssertNil(menu.first { $0.title == "Pause Protection" })
    }

    func testMenuWhenOff() {
        let menu = entries(Config(notifications: false))
        XCTAssertEqual(menu[0].title, "Protection is off")
        XCTAssertTrue(menu.contains(MenuEntry("Use Beats", .borrow("beats"))))
        XCTAssertTrue(menu.contains(MenuEntry("Notifications", .setNotifications(true))))
        XCTAssertTrue(actions(menu).contains(.turnOn))
        XCTAssertNil(menu.first { $0.title == "Pause Protection" })
    }

    func testBluetoothIsNeverOfferedAsPrimary() {
        XCTAssertFalse(actions(entries(Config())).contains(.choosePrimary("beats")))
    }
}
