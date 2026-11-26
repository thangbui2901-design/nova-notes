// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NOVAModules",
    defaultLocalization: "vi",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        // 14 Core Modules
        .library(name: "AppCore", targets: ["AppCore"]),
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "DataLayer", targets: ["DataLayer"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "AssetManagement", targets: ["AssetManagement"]),
        .library(name: "NoteEngine", targets: ["NoteEngine"]),
        .library(name: "DrawingEngine", targets: ["DrawingEngine"]),
        .library(name: "PDFEngine", targets: ["PDFEngine"]),
        .library(name: "SearchEngine", targets: ["SearchEngine"]),
        .library(name: "StudyEngine", targets: ["StudyEngine"]),
        .library(name: "AIEngine", targets: ["AIEngine"]),
        .library(name: "CloudSync", targets: ["CloudSync"]),
        .library(name: "AudioEngine", targets: ["AudioEngine"]),
        .library(name: "AnalyticsEngine", targets: ["AnalyticsEngine"]),
        // 12 Feature Modules
        .library(name: "Dashboard", targets: ["Dashboard"]),
        .library(name: "Subjects", targets: ["Subjects"]),
        .library(name: "Notebooks", targets: ["Notebooks"]),
        .library(name: "Notes", targets: ["Notes"]),
        .library(name: "Drawing", targets: ["Drawing"]),
        .library(name: "PDFReader", targets: ["PDFReader"]),
        .library(name: "Flashcards", targets: ["Flashcards"]),
        .library(name: "Quiz", targets: ["Quiz"]),
        .library(name: "StudyPlanner", targets: ["StudyPlanner"]),
        .library(name: "AIAssistant", targets: ["AIAssistant"]),
        .library(name: "KnowledgeLibrary", targets: ["KnowledgeLibrary"]),
        .library(name: "Settings", targets: ["Settings"])
    ],
    targets: [
        // MARK: - Core Modules (14)
        .target(name: "AppCore", dependencies: []),
        .target(name: "DesignSystem", dependencies: ["AppCore"]),
        .target(name: "DataLayer", dependencies: ["AppCore"]),
        .target(name: "Persistence", dependencies: ["AppCore", "DataLayer"]),
        .target(name: "AssetManagement", dependencies: ["AppCore", "DataLayer"]),
        .target(name: "NoteEngine", dependencies: ["AppCore", "DataLayer", "Persistence"]),
        .target(name: "DrawingEngine", dependencies: ["AppCore", "DataLayer", "AssetManagement"]),
        .target(name: "PDFEngine", dependencies: ["AppCore", "DataLayer", "AssetManagement"]),
        .target(name: "SearchEngine", dependencies: ["AppCore", "DataLayer"]),
        .target(name: "StudyEngine", dependencies: ["AppCore", "DataLayer", "Persistence"]),
        .target(name: "AIEngine", dependencies: ["AppCore", "DataLayer", "Persistence", "SearchEngine", "StudyEngine"]),
        .target(name: "CloudSync", dependencies: ["AppCore", "DataLayer", "Persistence", "AssetManagement"]),
        .target(name: "AudioEngine", dependencies: ["AppCore", "DataLayer", "AssetManagement"]),
        .target(name: "AnalyticsEngine", dependencies: ["AppCore", "DataLayer", "AssetManagement"]),

        // MARK: - Feature Modules (12)
        .target(name: "Dashboard", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine", "SearchEngine", "AnalyticsEngine"]),
        .target(name: "Subjects", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine"]),
        .target(name: "Notebooks", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine", "PDFEngine"]),
        .target(name: "Notes", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine", "SearchEngine", "AudioEngine"]),
        .target(name: "Drawing", dependencies: ["AppCore", "DesignSystem", "DataLayer", "AssetManagement", "DrawingEngine"]),
        .target(name: "PDFReader", dependencies: ["AppCore", "DesignSystem", "DataLayer", "AssetManagement", "PDFEngine"]),
        .target(name: "Flashcards", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "StudyEngine"]),
        .target(name: "Quiz", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "StudyEngine"]),
        .target(name: "StudyPlanner", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "StudyEngine"]),
        .target(name: "AIAssistant", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "AIEngine", "StudyEngine", "SearchEngine"]),
        .target(name: "KnowledgeLibrary", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "NoteEngine", "PDFEngine", "AnalyticsEngine"]),
        .target(name: "Settings", dependencies: ["AppCore", "DesignSystem", "DataLayer", "Persistence", "AssetManagement", "CloudSync", "AIEngine"]),

        // MARK: - Automated Unit Tests
        .testTarget(name: "AppCoreTests", dependencies: ["AppCore"]),
        .testTarget(name: "DataLayerTests", dependencies: ["AppCore", "DataLayer"]),
        .testTarget(name: "PersistenceTests", dependencies: ["AppCore", "DataLayer", "Persistence"]),
        .testTarget(name: "NoteEngineTests", dependencies: ["AppCore", "DataLayer", "Persistence", "NoteEngine"]),
        .testTarget(name: "SearchEngineTests", dependencies: ["AppCore", "DataLayer", "Persistence", "NoteEngine", "SearchEngine"]),
        .testTarget(name: "AssetManagementTests", dependencies: ["AppCore", "DataLayer", "Persistence", "AssetManagement", "PDFEngine", "DrawingEngine"]),
        .testTarget(name: "StudyEngineTests", dependencies: ["AppCore", "DataLayer", "Persistence", "StudyEngine"]),
        .testTarget(name: "AIEngineTests", dependencies: ["AppCore", "DataLayer", "Persistence", "NoteEngine", "SearchEngine", "StudyEngine", "AIEngine"]),
        .testTarget(name: "CloudSyncTests", dependencies: ["AppCore", "DataLayer", "Persistence", "AssetManagement", "CloudSync"])
    ]
)
