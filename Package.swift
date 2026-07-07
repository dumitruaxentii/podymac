// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Pody",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "Pody",
            path: "Sources/Pody",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
