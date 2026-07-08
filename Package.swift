// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "PodyMac",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "PodyMac",
            path: "Sources/PodyMac",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
