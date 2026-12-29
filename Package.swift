// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MoteKeyBootstrap",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(name: "MoteKeyShared", targets: ["MoteKeyShared"]),
        .library(name: "MoteKeyHostAppCore", targets: ["MoteKeyHostAppCore"]),
        .library(name: "MoteKeyKeyboardRuntimeCore", targets: ["MoteKeyKeyboardRuntimeCore"])
    ],
    targets: [
        .target(
            name: "MoteKeyShared",
            path: "Shared"
        ),
        .target(
            name: "MoteKeyHostAppCore",
            dependencies: ["MoteKeyShared"],
            path: "HostApp",
            exclude: [
                "HostRootView.swift",
                "Views"
            ],
            sources: [
                "AppGroupStore.swift",
                "TextHabitAnalyzer.swift",
                "HostAppState.swift",
                "HostCopy.swift",
                "HostRoute.swift"
            ]
        ),
        .target(
            name: "MoteKeyKeyboardRuntimeCore",
            dependencies: ["MoteKeyShared"],
            path: "KeyboardExtension",
            exclude: ["UI"],
            sources: [
                "Services",
                "State"
            ]
        ),
        .testTarget(
            name: "MoteKeySharedTests",
            dependencies: ["MoteKeyShared"],
            path: "Tests/MoteKeySharedTests"
        ),
        .testTarget(
            name: "MoteKeyHostAppCoreTests",
            dependencies: ["MoteKeyHostAppCore", "MoteKeyShared"],
            path: "Tests/MoteKeyHostAppCoreTests"
        ),
        .testTarget(
            name: "MoteKeyKeyboardRuntimeCoreTests",
            dependencies: ["MoteKeyKeyboardRuntimeCore", "MoteKeyShared"],
            path: "Tests/MoteKeyKeyboardRuntimeCoreTests"
        )
    ]
)
