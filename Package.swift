// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NameYourScreenshot",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "NameYourScreenshot", targets: ["NameYourScreenshot"]),
    ],
    targets: [
        // Everything that can be tested without a running app: naming, renaming, undo, detection.
        .target(name: "NameYourScreenshotCore"),
        // The menu-bar app: UI, folder watching and wiring.
        .executableTarget(
            name: "NameYourScreenshot",
            dependencies: ["NameYourScreenshotCore"]
        ),
        // Developer tool for tuning names: prints what was read and what the model answered.
        .executableTarget(
            name: "nys-explain",
            dependencies: ["NameYourScreenshotCore"]
        ),
        .testTarget(
            name: "NameYourScreenshotCoreTests",
            dependencies: ["NameYourScreenshotCore"]
        ),
    ]
)
