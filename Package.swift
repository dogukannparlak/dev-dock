// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevDock",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "DevDockCore", targets: ["DevDockCore"]),
        .executable(name: "DevDock", targets: ["DevDock"])
    ],
    targets: [
        .target(
            name: "DevDockCore"
        ),
        .executableTarget(
            name: "DevDock",
            dependencies: ["DevDockCore"]
        ),
        .testTarget(
            name: "DevDockCoreTests",
            dependencies: ["DevDockCore"]
        )
    ]
)
