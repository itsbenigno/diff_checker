// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DiffChecker",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "DiffEngine", targets: ["DiffEngine"]),
        .executable(name: "DiffChecker", targets: ["DiffCheckerApp"])
    ],
    targets: [
        .target(
            name: "DiffEngine",
            path: "Sources/DiffEngine"
        ),
        .executableTarget(
            name: "DiffCheckerApp",
            dependencies: ["DiffEngine"],
            path: "Sources/DiffCheckerApp"
        ),
        .testTarget(
            name: "DiffEngineTests",
            dependencies: ["DiffEngine"],
            path: "Tests/DiffEngineTests"
        )
    ]
)
