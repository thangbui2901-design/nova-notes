import Foundation
import SwiftData
import AppCore
import DataLayer

public enum PersistenceStorageMode: Sendable, Equatable {
    case cloudKitPrivate(containerIdentifier: String)
    case localOnly
    case inMemory
}

public struct PersistenceBootstrapResult {
    public let container: ModelContainer
    public let activeMode: PersistenceStorageMode
    public let fallbackReason: String?

    public var isCloudKitActive: Bool {
        if case .cloudKitPrivate = activeMode { return true }
        return false
    }

    public init(container: ModelContainer, activeMode: PersistenceStorageMode, fallbackReason: String? = nil) {
        self.container = container
        self.activeMode = activeMode
        self.fallbackReason = fallbackReason
    }
}

/// Builds the SwiftData ModelContainer with NOVASchemaV1 and NOVAMigrationPlan.
/// Guarantees local-first availability by gracefully falling back to local SQLite if CloudKit is unavailable.
public enum ModelContainerFactory {
    private static let logger = AppLogger(category: .persistence)

    @MainActor
    public static func makeContainer(
        preferredMode: PersistenceStorageMode = .cloudKitPrivate(
            containerIdentifier: AppEnvironment.cloudKitContainerIdentifier
        )
    ) throws -> PersistenceBootstrapResult {
        let schema = NOVAMigrationPlan.currentSchema

        switch preferredMode {
        case .inMemory:
            let config = ModelConfiguration(
                "NOVANotesInMemory",
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
            let container = try ModelContainer(
                for: schema,
                migrationPlan: NOVAMigrationPlan.self,
                configurations: [config]
            )
            return PersistenceBootstrapResult(container: container, activeMode: .inMemory)

        case .localOnly:
            let config = ModelConfiguration(
                "NOVANotesLocal",
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .none
            )
            let container = try ModelContainer(
                for: schema,
                migrationPlan: NOVAMigrationPlan.self,
                configurations: [config]
            )
            return PersistenceBootstrapResult(container: container, activeMode: .localOnly)

        case .cloudKitPrivate(let containerIdentifier):
            do {
                let cloudConfig = ModelConfiguration(
                    "NOVANotesStore",
                    schema: schema,
                    isStoredInMemoryOnly: false,
                    cloudKitDatabase: .private(containerIdentifier)
                )
                let container = try ModelContainer(
                    for: schema,
                    migrationPlan: NOVAMigrationPlan.self,
                    configurations: [cloudConfig]
                )
                logger.info("Initialized SwiftData ModelContainer with private CloudKit database.")
                return PersistenceBootstrapResult(
                    container: container,
                    activeMode: .cloudKitPrivate(containerIdentifier: containerIdentifier)
                )
            } catch {
                logger.warning("CloudKit ModelContainer failed (\(error.localizedDescription)); falling back to local-only SQLite store.")
                do {
                    let localConfig = ModelConfiguration(
                        "NOVANotesStore",
                        schema: schema,
                        isStoredInMemoryOnly: false,
                        cloudKitDatabase: .none
                    )
                    let fallbackContainer = try ModelContainer(
                        for: schema,
                        migrationPlan: NOVAMigrationPlan.self,
                        configurations: [localConfig]
                    )
                    return PersistenceBootstrapResult(
                        container: fallbackContainer,
                        activeMode: .localOnly,
                        fallbackReason: error.localizedDescription
                    )
                } catch let fallbackError {
                    throw NOVAError.persistenceInitializationFailed(reason: fallbackError.localizedDescription)
                }
            }
        }
    }
}
