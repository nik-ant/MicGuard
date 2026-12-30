import Foundation

/// The Homebrew prefix if `executable` (symlinks resolved) belongs to the micguard package.
public func homebrewPrefix(of executable: URL) -> URL? {
    let parts = executable.pathComponents
    guard let cellar = parts.firstIndex(of: "Cellar"), parts.count > cellar + 2, parts[cellar + 1] == "micguard" else { return nil }
    return URL(fileURLWithPath: NSString.path(withComponents: Array(parts[..<cellar])))
}

public struct AgentExecutable: Equatable {
    public let path: String
    /// The running executable must be copied to `path` first.
    public let needsCopy: Bool
}

/// Chooses a path for the login agent that survives `brew upgrade` and `swift package clean`.
public func agentExecutable(running executable: URL, installed: URL) -> AgentExecutable {
    if let prefix = homebrewPrefix(of: executable) {
        // The Cellar path contains the version; opt always links to the current one.
        return AgentExecutable(path: prefix.appendingPathComponent("opt/micguard/bin/micguard").path, needsCopy: false)
    }
    if executable.pathComponents.contains(".build") { return AgentExecutable(path: installed.path, needsCopy: true) }
    return AgentExecutable(path: executable.path, needsCopy: false)
}

/// Copies through a temporary file and rename: overwriting a running binary in place would break its code signature.
public func installCopy(of source: URL, to destination: URL) throws {
    let directory = destination.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let temporary = directory.appendingPathComponent(".micguard-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: temporary) }
    try FileManager.default.copyItem(at: source, to: temporary)
    guard rename(temporary.path, destination.path) == 0 else { throw Failure("Cannot install \(destination.path): \(String(cString: strerror(errno)))") }
}

/// Empties the log once it exceeds `limit`; launchd keeps appending to the same file.
public func trimLog(at url: URL, limit: Int = 1_000_000) {
    guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int, size > limit else { return }
    _ = truncate(url.path, 0)
}
