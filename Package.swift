// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AeroMouse",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "AeroMouseCore"),
        .executableTarget(name: "AeroMouse", dependencies: ["AeroMouseCore"]),
        .testTarget(name: "AeroMouseCoreTests", dependencies: ["AeroMouseCore"]),
    ]
)
