// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Snapinator",
    platforms: [.iOS("26.0")],
    dependencies: [
        // Google Sign-In
        .package(
            url: "https://github.com/google/GoogleSignIn-iOS",
            from: "7.0.0"
        ),
        // Azure Notification Hubs
        .package(
            url: "https://github.com/Azure/azure-notificationhubs-ios",
            from: "3.2.0"
        ),
        // Swift Collections (Deque for message queue)
        .package(
            url: "https://github.com/apple/swift-collections",
            from: "1.1.0"
        ),
        // GRDB — SQLite + SQLCipher
        .package(
            url: "https://github.com/groue/GRDB.swift",
            from: "6.0.0"
        ),
        // Nuke — async image loading
        .package(
            url: "https://github.com/kean/Nuke",
            from: "12.0.0"
        ),
    ],
    targets: [
        .target(
            name: "Snapinator",
            dependencies: [
                .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS"),
                .product(name: "AzureNotificationHubs", package: "azure-notificationhubs-ios"),
                .product(name: "Collections", package: "swift-collections"),
                .product(name: "GRDB", package: "GRDB.swift"),
                .product(name: "Nuke", package: "Nuke"),
                .product(name: "NukeUI", package: "Nuke"),
            ],
            path: "Snapinator",
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
        .testTarget(
            name: "SnapinatorTests",
            dependencies: ["Snapinator"],
            path: "SnapinatorTests"
        ),
    ]
)
