// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DionOS",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        // xtool builds DionApp as the iOS app and DionWidget as its widget extension (see xtool.yml).
        .library(name: "DionApp", targets: ["DionApp"]),
        .library(name: "DionWidget", targets: ["DionWidget"]),
    ],
    targets: [
        .target(name: "DionCore"),
        .executableTarget(name: "DionOS", dependencies: ["DionCore"]),
        // SwiftUI app. Sources are wrapped in `#if canImport(SwiftUI)`,
        // so on Linux this target compiles to nothing.
        .target(name: "DionApp", dependencies: ["DionCore", "DionTheme"]),
        // Colors shared by the app and the widget (SwiftUI, wrapped like the app).
        .target(name: "DionTheme"),
        // Home-screen widget, wrapped in `#if canImport(WidgetKit)` like the app.
        // xtool links extensions with Foundation's _NSExtensionMain as the entry point, so nothing
        // references our code and dead stripping removes it. `-u _main` keeps the @main widget bundle.
        .target(
            name: "DionWidget",
            dependencies: ["DionCore", "DionTheme"],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-u", "-Xlinker", "_main"], .when(platforms: [.iOS]))]
        ),
        .testTarget(name: "DionCoreTests", dependencies: ["DionCore"]),
    ]
)
