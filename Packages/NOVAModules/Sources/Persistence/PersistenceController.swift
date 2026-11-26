import Foundation
import Observation
import SwiftData
import AppCore
import DataLayer

/// Central MainActor coordinator for SwiftData persistence, seeding, and sync status reporting.
@MainActor
@Observable
public final class PersistenceController {
    public let container: ModelContainer
    public let environment: AppEnvironment
    public let syncStatusStore: SyncStatusStore
    public private(set) var activeMode: PersistenceStorageMode
    public private(set) var fallbackReason: String?
    public private(set) var lastReconciliationReport: ReconciliationReport = .empty

    private let logger = AppLogger(category: .persistence)

    public init(
        preferredMode: PersistenceStorageMode? = nil,
        environment: AppEnvironment? = nil,
        syncStatusStore: SyncStatusStore = SyncStatusStore()
    ) throws {
        let resolvedEnv = environment ?? AppEnvironment.current()
        self.environment = resolvedEnv
        self.syncStatusStore = syncStatusStore

        let targetMode: PersistenceStorageMode
        if let preferredMode {
            targetMode = preferredMode
        } else if resolvedEnv.isRunningInPreviews || resolvedEnv.isRunningUnitTests {
            targetMode = .inMemory
        } else {
            targetMode = .cloudKitPrivate(containerIdentifier: AppEnvironment.cloudKitContainerIdentifier)
        }

        let result = try ModelContainerFactory.makeContainer(preferredMode: targetMode)
        self.container = result.container
        self.activeMode = result.activeMode
        self.fallbackReason = result.fallbackReason

        let initialSyncSnapshot: SyncStatusSnapshot
        if result.isCloudKitActive {
            initialSyncSnapshot = SyncStatusSnapshot(
                state: .synced,
                lastSuccessfulSyncAt: Date(),
                statusDetail: "Private iCloud database connected and ready.",
                isCloudKitEnabled: true
            )
        } else if let reason = result.fallbackReason {
            initialSyncSnapshot = SyncStatusSnapshot(
                state: .waitingForNetwork,
                statusDetail: "Running in local-first offline mode (\(reason)).",
                isCloudKitEnabled: false
            )
        } else {
            initialSyncSnapshot = SyncStatusSnapshot(
                state: .synced,
                statusDetail: "Local-first storage active.",
                isCloudKitEnabled: false
            )
        }
        self.syncStatusStore.update(initialSyncSnapshot)
    }

    /// Runs idempotent startup tasks: built-in templates, default settings, and out-of-order link reconciliation.
    public func performStartupMaintenance() throws {
        let context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(in: context, deviceID: environment.deviceID)
        let report = try RelationshipReconciler.reconcileAll(in: context, deviceID: environment.deviceID)
        self.lastReconciliationReport = report
        if report.totalRelinkedCount > 0 {
            logger.info("Reconciled \(report.totalRelinkedCount) out-of-order relationships on startup.")
        }
    }
}
