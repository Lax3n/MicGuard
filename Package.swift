// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MicGuard",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MicGuard", targets: ["MicGuard"])
    ],
    targets: [
        .executableTarget(
            name: "MicGuard",
            path: "Sources/MicGuard"
        )
    ]
)
