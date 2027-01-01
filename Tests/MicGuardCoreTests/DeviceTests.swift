import CoreAudio
import XCTest
@testable import MicGuardCore

final class DeviceTests: XCTestCase {
    let builtIn = Device(id: 1, uid: "built-in", name: "Mac", transport: kAudioDeviceTransportTypeBuiltIn)
    let usb = Device(id: 2, uid: "usb", name: "USB", transport: kAudioDeviceTransportTypeUSB)
    let virtual = Device(id: 3, uid: "a-virtual", name: "Virtual", transport: kAudioDeviceTransportTypeVirtual)
    let phone = Device(id: 4, uid: "0-phone", name: "iPhone", transport: kAudioDeviceTransportTypeContinuityCaptureWireless)
    let headset = Device(id: 5, uid: "headset", name: "Beats", transport: kAudioDeviceTransportTypeBluetooth)
    let headsetLE = Device(id: 6, uid: "headset-le", name: "Buds", transport: kAudioDeviceTransportTypeBluetoothLE)

    func testPrimaryThenFallbacksInOrder() {
        let config = Config(primary: "usb", fallbacks: ["a-virtual", "0-phone"])
        XCTAssertEqual(resolve(config, [phone, virtual, usb, builtIn])?.uid, "usb")
        XCTAssertEqual(resolve(config, [phone, virtual, builtIn])?.uid, "a-virtual")
        XCTAssertEqual(resolve(config, [phone, builtIn])?.uid, "0-phone")
        XCTAssertEqual(resolve(config, [builtIn])?.uid, "built-in")
    }

    func testAutomaticChoicePrefersBuiltInThenUSB() {
        XCTAssertEqual(resolve(Config(), [phone, virtual, usb, builtIn])?.uid, "built-in")
        XCTAssertEqual(resolve(Config(), [phone, virtual, usb])?.uid, "usb")
    }

    func testVirtualAndPhoneInputsAreNeverAutomatic() {
        XCTAssertNil(resolve(Config(), [phone, virtual, headset]))
        XCTAssertEqual(resolve(Config(primary: "a-virtual"), [phone, virtual])?.uid, "a-virtual")
    }

    func testBluetoothIsRejectedEvenWhenConfigured() {
        XCTAssertNil(resolve(Config(primary: "headset", fallbacks: ["headset-le"]), [headset, headsetLE]))
    }

    func testOnlyDevicesAllowedAsSystemInputAreSelectable() {
        XCTAssertTrue(isSelectableInput(hasChannels: true, alive: true, canBeDefault: 1))
        XCTAssertTrue(isSelectableInput(hasChannels: true, alive: true, canBeDefault: nil))
        XCTAssertFalse(isSelectableInput(hasChannels: true, alive: true, canBeDefault: 0))
        XCTAssertFalse(isSelectableInput(hasChannels: false, alive: true, canBeDefault: 1))
        XCTAssertFalse(isSelectableInput(hasChannels: true, alive: false, canBeDefault: 1))
    }

    func testNamesAreRememberedForChosenDevicesOnly() {
        var config = Config(primary: "usb", fallbacks: ["a-virtual"], names: ["usb": "Old", "a-virtual": "Kept", "dropped": "X"])
        config.rememberNames([usb, builtIn])
        XCTAssertEqual(config.names, ["usb": "USB", "a-virtual": "Kept"])
        config.rememberNames([Device(id: 2, uid: "usb", name: "", transport: kAudioDeviceTransportTypeUSB)])
        XCTAssertEqual(config.name(of: "usb"), "USB")
        XCTAssertEqual(config.name(of: "other"), "other")
    }

    func testMatchByUIDNameAndID() throws {
        for query in ["usb", "USB", "2"] { XCTAssertEqual(try match(query, [builtIn, usb]).uid, "usb") }
        XCTAssertThrowsError(try match("missing", [builtIn, usb]))
    }

    func testMatchRejectsAmbiguousNameButAcceptsUID() throws {
        let twin = Device(id: 7, uid: "usb-2", name: "USB", transport: kAudioDeviceTransportTypeUSB)
        XCTAssertThrowsError(try match("USB", [usb, twin]))
        XCTAssertEqual(try match("usb-2", [usb, twin]).id, 7)
    }
}
