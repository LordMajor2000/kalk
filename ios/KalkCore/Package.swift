// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KalkCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "KalkCore",
            targets: ["KalkCore"]
        )
    ],
    targets: [
        .target(
            name: "KalkCore",
            path: "Sources/KalkCore"
        ),
        .testTarget(
            name: "KalkCoreTests",
            dependencies: ["KalkCore"],
            path: "Tests/KalkCoreTests"
        )
    ]
)
