// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "TimeTracker",
    platforms: [
        .macOS(.v15)
    ],
    targets: [
        .target(
            name: "TimeTrackerLedger",
            path: "Sources/Ledger"
        ),
        .executableTarget(
            name: "TimeTracker",
            dependencies: ["TimeTrackerLedger"],
            path: "Sources",
            exclude: ["Ledger"],
            resources: [
                .copy("../Resources/Assets.xcassets")
            ]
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
