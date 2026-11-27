// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DionOS",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        // xtool builds the package's single library product as the iOS app.
        .library(name: "DionApp", targets: ["DionApp"]),
    ],
    targets: [
        .target(name: "DionCore"),
        .executableTarget(name: "DionOS", dependencies: ["DionCore"]),
        // SwiftUI app. Sources are wrapped in `#if canImport(SwiftUI)`,
        // so on Linux this target compiles to nothing.
        .target(name: "DionApp", dependencies: ["DionCore"]),
        .testTarget(name: "DionCoreTests", dependencies: ["DionCore"]),
    ]
)
