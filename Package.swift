// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "TimeTracker",
    platforms: [
        .macOS(.v15)
    ],
    targets: [
        .target(
            name: "TimeTrackerWindowing",
            path: "Sources/Windowing"
        ),
        .target(
            name: "TimeTrackerLedger",
            path: "Sources/Ledger"
        ),
        .executableTarget(
            name: "TimeTracker",
            dependencies: ["TimeTrackerWindowing", "TimeTrackerLedger"],
            path: "Sources",
            exclude: ["Windowing", "Ledger"],
            resources: [
                .copy("../Resources/Assets.xcassets")
            ]
        ),
        .executableTarget(
            name: "WindowFramePolicyCheck",
            dependencies: ["TimeTrackerWindowing"],
            path: "Tests/WindowFramePolicyCheck"
        ),
        .executableTarget(
            name: "LedgerCheck",
            dependencies: ["TimeTrackerLedger"],
            path: "Tests/LedgerCheck"
        ),
        .testTarget(
            name: "TimeTrackerTests",
            dependencies: ["TimeTracker", "TimeTrackerLedger"],
            path: "Tests/TimeTrackerTests"
        )
    ]
)
