import XCTest
@testable import MicGuardCore

final class FileTests: XCTestCase {
    var directory: URL!
    var config: URL { directory.appendingPathComponent("settings/config.json") }
    var backup: URL { directory.appendingPathComponent("settings/config.invalid.json") }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("micguard-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: config.deletingLastPathComponent(), withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    // MARK: Settings

    func testMissingFileGivesDefaults() throws { XCTAssertEqual(try Config.load(from: config), Config()) }

    func testSaveAndLoad() throws {
        let value = Config(primary: "a", fallbacks: ["b", "c"], locked: true, pausedUntil: Date(timeIntervalSinceReferenceDate: 1000), notifications: false, menuBarIcon: false, names: ["a": "Desk Mic"])
        try value.save(to: config)
        XCTAssertEqual(try Config.load(from: config), value)
    }

    func testMissingAndUnknownKeysAreAccepted() throws {
        try Data(#"{"primary":"a","locked":true,"future":1}"#.utf8).write(to: config)
        XCTAssertEqual(try Config.load(from: config), Config(primary: "a", locked: true))
        try Data("{}".utf8).write(to: config)
        XCTAssertEqual(try Config.load(from: config), Config())
    }

    func testUnreadableFileIsReportedAndKept() throws {
        try Data("broken".utf8).write(to: config)
        try Data("older".utf8).write(to: backup)
        XCTAssertThrowsError(try Config.load(from: config))
        let result = try Config.loadOrSetAside(from: config, backup: backup)
        XCTAssertTrue(result.setAside)
        XCTAssertEqual(result.config, Config())
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), "broken")
        XCTAssertFalse(FileManager.default.fileExists(atPath: config.path))
    }

    func testValidFileIsNotSetAside() throws {
        try Config(primary: "a").save(to: config)
        let result = try Config.loadOrSetAside(from: config, backup: backup)
        XCTAssertFalse(result.setAside)
        XCTAssertEqual(result.config.primary, "a")
        XCTAssertFalse(FileManager.default.fileExists(atPath: backup.path))
    }

    // MARK: Agent executable

    let installed = URL(fileURLWithPath: "/Users/me/.local/bin/micguard")

    func testHomebrewUsesVersionIndependentPath() {
        let running = URL(fileURLWithPath: "/opt/homebrew/Cellar/micguard/0.1.0/bin/micguard")
        XCTAssertEqual(homebrewPrefix(of: running)?.path, "/opt/homebrew")
        XCTAssertEqual(agentExecutable(running: running, installed: installed),
                       AgentExecutable(path: "/opt/homebrew/opt/micguard/bin/micguard", needsCopy: false))
        XCTAssertNil(homebrewPrefix(of: URL(fileURLWithPath: "/opt/homebrew/Cellar/other/1/bin/micguard")))
    }

    func testBuildFolderIsCopiedAndOtherLocationsAreKept() {
        let built = URL(fileURLWithPath: "/src/My Project/.build/release/micguard")
        XCTAssertEqual(agentExecutable(running: built, installed: installed), AgentExecutable(path: installed.path, needsCopy: true))
        XCTAssertEqual(agentExecutable(running: installed, installed: installed), AgentExecutable(path: installed.path, needsCopy: false))
    }

    func testInstallCopyReplacesExistingFile() throws {
        let source = directory.appendingPathComponent("source"), destination = directory.appendingPathComponent("bin/micguard")
        for content in ["one", "two"] {
            try Data(content.utf8).write(to: source)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: source.path)
            try installCopy(of: source, to: destination)
            XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), content)
        }
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: destination.path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: destination.deletingLastPathComponent().path), ["micguard"])
    }

    func testLogIsTrimmedOnlyAboveLimit() throws {
        let log = directory.appendingPathComponent("log")
        try Data(count: 10).write(to: log)
        trimLog(at: log, limit: 10)
        XCTAssertEqual(try Data(contentsOf: log).count, 10)
        trimLog(at: log, limit: 9)
        XCTAssertEqual(try Data(contentsOf: log).count, 0)
    }
}
