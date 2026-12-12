// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HeedMac",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "HeedMac",
            resources: [.copy("Resources/engine.js")]
        )
    ]
)
