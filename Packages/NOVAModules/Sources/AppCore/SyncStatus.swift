import Foundation
import Observation

/// Required synchronization states for NOVA Notes iCloud status indicator.
public enum SyncState: String, Codable, Sendable, CaseIterable, Equatable {
    case synced
    case syncing
    case waitingForNetwork
    case pending
    case failed

    public var displayTitle: String {
        switch self {
        case .synced: return "Synced"
        case .syncing: return "Syncing"
        case .waitingForNetwork: return "Waiting for Network"
        case .pending: return "Pending"
        case .failed: return "Sync Failed"
        }
    }

    public var systemImage: String {
        switch self {
        case .synced: return "checkmark.icloud"
        case .syncing: return "arrow.triangle.2.circlepath.icloud"
        case .waitingForNetwork: return "icloud.slash"
        case .pending: return "clock.arrow.circlepath"
        case .failed: return "exclamationmark.icloud"
        }
    }
}

/// Immutable snapshot of current synchronization telemetry.
public struct SyncStatusSnapshot: Sendable, Equatable {
    public let state: SyncState
    public let lastSuccessfulSyncAt: Date?
    public let pendingUploadCount: Int
    public let pendingDownloadCount: Int
    public let statusDetail: String
    public let isCloudKitEnabled: Bool

    public init(
        state: SyncState = .synced,
        lastSuccessfulSyncAt: Date? = nil,
        pendingUploadCount: Int = 0,
        pendingDownloadCount: Int = 0,
        statusDetail: String = "Local-first storage active",
        isCloudKitEnabled: Bool = false
    ) {
        self.state = state
        self.lastSuccessfulSyncAt = lastSuccessfulSyncAt
        self.pendingUploadCount = pendingUploadCount
        self.pendingDownloadCount = pendingDownloadCount
        self.statusDetail = statusDetail
        self.isCloudKitEnabled = isCloudKitEnabled
    }
}

/// Observable store for non-blocking sync status UI updates.
@MainActor
@Observable
public final class SyncStatusStore {
    public private(set) var snapshot: SyncStatusSnapshot

    public init(initialSnapshot: SyncStatusSnapshot = SyncStatusSnapshot()) {
        self.snapshot = initialSnapshot
    }

    public func update(_ newSnapshot: SyncStatusSnapshot) {
        snapshot = newSnapshot
    }
}
