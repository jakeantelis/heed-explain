// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HeedMac",
    platforms: [.macOS(.v13)],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")], // updates; MIT
    targets: [
        .executableTarget(
            name: "HeedMac",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            resources: [.copy("Resources/engine.js")]
        )
    ]
)
