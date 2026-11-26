import Foundation
import SwiftData
import AppCore

/// Per-entity or per-zone CloudKit synchronization checkpoint & conflict tracking metadata.
@Model
public final class SyncMetadata: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var entityType: String = ""
    public var entityID: UUID = UUID()
    public var cloudRecordName: String? = nil
    public var changeTag: String? = nil
    public var syncStateRaw: String = SyncState.pending.rawValue
    public var lastSyncedAt: Date? = nil
    public var hasUnresolvedConflict: Bool = false
    public var conflictDescription: String? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var syncState: SyncState {
        get { SyncState(rawValue: syncStateRaw) ?? .pending }
        set { syncStateRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        entityType: String,
        entityID: UUID,
        syncState: SyncState = .pending,
        deviceID: String = ""
    ) {
        self.id = id
        self.entityType = entityType
        self.entityID = entityID
        self.syncStateRaw = syncState.rawValue
        self.lastModifiedDeviceID = deviceID
    }
}

/// Audit log of local or iCloud backup snapshots for safe restore.
@Model
public final class BackupRecord: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var label: String = ""
    public var formatRaw: String = BackupFormatKind.localArchive.rawValue
    public var archiveRelativePath: String = ""
    public var checksumSHA256: String = ""
    public var totalBytes: Int64 = 0
    public var schemaVersionAtBackup: Int = 1
    public var recordCountSummary: String = ""

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var format: BackupFormatKind {
        get { BackupFormatKind(rawValue: formatRaw) ?? .localArchive }
        set { formatRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        label: String,
        format: BackupFormatKind = .localArchive,
        archiveRelativePath: String = "",
        checksumSHA256: String = "",
        totalBytes: Int64 = 0,
        deviceID: String = ""
    ) {
        self.id = id
        self.label = label
        self.formatRaw = format.rawValue
        self.archiveRelativePath = archiveRelativePath
        self.checksumSHA256 = checksumSHA256
        self.totalBytes = totalBytes
        self.lastModifiedDeviceID = deviceID
    }
}

/// Application-wide synced configuration (never stores secret API keys).
@Model
public final class AppSettings: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var iCloudSyncEnabled: Bool = true
    public var preferOnDeviceAI: Bool = true
    public var externalAIConsentGranted: Bool = false
    public var externalAIConsentDate: Date? = nil
    public var externalAIProviderName: String = ""
    public var defaultPaperStyleRaw: String = PaperStyleType.ruled.rawValue
    public var defaultPaperToneRaw: String = "ivory"
    public var defaultStudyPomodoroMinutes: Int = 25
    public var defaultBreakMinutes: Int = 5
    public var preferredLanguageCode: String = "en"

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public init(id: UUID = UUID(), deviceID: String = "") {
        self.id = id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Extensible key-value user preference record for UI, Apple Pencil, and study tweaks.
@Model
public final class UserPreference: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var key: String = ""
    public var value: String = ""
    public var category: String = "general"

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public init(
        id: UUID = UUID(),
        key: String,
        value: String,
        category: String = "general",
        deviceID: String = ""
    ) {
        self.id = id
        self.key = key
        self.value = value
        self.category = category
        self.lastModifiedDeviceID = deviceID
    }
}
