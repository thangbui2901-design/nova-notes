// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NOVAModules",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        // Phase 1 Core Modules
        .library(name: "AppCore", targets: ["AppCore"]),
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "DataLayer", targets: ["DataLayer"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        // Phase 2 Core Modules
        .library(name: "NoteEngine", targets: ["NoteEngine"]),
        .library(name: "SearchEngine", targets: ["SearchEngine"]),
        // Phase 2 Feature Modules
        .library(name: "Dashboard", targets: ["Dashboard"]),
        .library(name: "Subjects", targets: ["Subjects"]),
        .library(name: "Notebooks", targets: ["Notebooks"]),
        .library(name: "Notes", targets: ["Notes"])
    ],
    targets: [
        // MARK: - Phase 1 Core Modules
        .target(
            name: "AppCore",
            dependencies: [],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "DesignSystem",
            dependencies: ["AppCore"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "DataLayer",
            dependencies: ["AppCore"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "Persistence",
            dependencies: ["AppCore", "DataLayer"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),

        // MARK: - Phase 2 Core Modules
        .target(
            name: "NoteEngine",
            dependencies: ["AppCore", "DataLayer", "Persistence"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "SearchEngine",
            dependencies: ["AppCore", "DataLayer"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),

        // MARK: - Phase 2 Feature Modules
        .target(
            name: "Subjects",
            dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "Notebooks",
            dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "Notes",
            dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine", "SearchEngine"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .target(
            name: "Dashboard",
            dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine", "SearchEngine"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),

        // MARK: - Unit Test Targets
        .testTarget(
            name: "AppCoreTests",
            dependencies: ["AppCore"]
        ),
        .testTarget(
            name: "DataLayerTests",
            dependencies: ["AppCore", "DataLayer"]
        ),
        .testTarget(
            name: "PersistenceTests",
            dependencies: ["AppCore", "DataLayer", "Persistence"]
        ),
        .testTarget(
            name: "NoteEngineTests",
            dependencies: ["AppCore", "DataLayer", "Persistence", "NoteEngine"]
        ),
        .testTarget(
            name: "SearchEngineTests",
            dependencies: ["AppCore", "DataLayer", "Persistence", "NoteEngine", "SearchEngine"]
        )
    ]
)
