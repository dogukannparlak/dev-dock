// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevDock",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "DevDockCore", targets: ["DevDockCore"]),
        .executable(name: "DevDock", targets: ["DevDock"])
    ],
    targets: [
        .target(name: "DevDockPTY"),
        .target(
            name: "DevDockCore",
            dependencies: ["DevDockPTY"]
        ),
        .executableTarget(
            name: "DevDock",
            dependencies: ["DevDockCore"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "DevDockCoreTests",
            dependencies: ["DevDockCore"]
        )
    ]
)
