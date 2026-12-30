// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "MicGuard",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "micguard", targets: ["MicGuard"])],
    targets: [
        .target(name: "MicGuardCore"),
        .executableTarget(name: "MicGuard", dependencies: ["MicGuardCore"]),
        .testTarget(name: "MicGuardCoreTests", dependencies: ["MicGuardCore"]),
    ]
)
