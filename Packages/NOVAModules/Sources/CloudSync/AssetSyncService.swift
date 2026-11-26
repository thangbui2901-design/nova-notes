import Foundation
import SwiftData
import Network
import CloudKit
import AppCore
import DataLayer
import AssetManagement

public enum ConflictResolutionStrategy: String, CaseIterable, Sendable {
    case keepLocal
    case keepRemote
    case keepBothCopy
}

public struct SyncConflictInfo: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let entityType: String
    public let entityID: UUID
    public let localVersion: Int
    public let remoteVersion: Int
    public let localUpdatedAt: Date
    public let remoteUpdatedAt: Date

    public init(
        id: UUID = UUID(),
        entityType: String,
        entityID: UUID,
        localVersion: Int,
        remoteVersion: Int,
        localUpdatedAt: Date,
        remoteUpdatedAt: Date
    ) {
        self.id = id
        self.entityType = entityType
        self.entityID = entityID
        self.localVersion = localVersion
        self.remoteVersion = remoteVersion
        self.localUpdatedAt = localUpdatedAt
        self.remoteUpdatedAt = remoteUpdatedAt
    }
}

/// Pure conflict detector and exponential backoff retry calculator for CloudKit sync.
public enum SyncConflictAndRetryPolicy: Sendable {
    public static func retryDelaySeconds(forAttempt attempt: Int, maxDelaySeconds: Double = 300) -> Double {
        guard attempt > 0 else { return 2.0 }
        let raw = pow(2.0, Double(min(attempt, 10)))
        return min(maxDelaySeconds, raw)
    }

    public static func detectConflict(
        entityType: String,
        entityID: UUID,
        localVersion: Int,
        remoteVersion: Int,
        localUpdatedAt: Date,
        remoteUpdatedAt: Date,
        localDeviceID: String,
        remoteDeviceID: String
    ) -> SyncConflictInfo? {
        guard localDeviceID != remoteDeviceID else { return nil }
        // Conflict exists when two devices diverged at the same or overlapping version with distinct timestamps
        if localVersion == remoteVersion && abs(localUpdatedAt.timeIntervalSince(remoteUpdatedAt)) > 1.0 {
            return SyncConflictInfo(
                entityType: entityType,
                entityID: entityID,
                localVersion: localVersion,
                remoteVersion: remoteVersion,
                localUpdatedAt: localUpdatedAt,
                remoteUpdatedAt: remoteUpdatedAt
            )
        }
        return nil
    }
}

/// Non-blocking CloudKit CKAsset upload/download queue with checksum verification and offline fallback.
@MainActor
public final class AssetSyncService {
    private let context: ModelContext
    private let storage: AssetStorageService
    private let syncStatusStore: SyncStatusStore
    private let containerIdentifier: String
    private let isCloudKitEnabled: Bool
    private let deviceID: String
    private let logger = AppLogger(category: .sync)

    public private(set) var isNetworkReachable: Bool = true
    private var pathMonitor: NWPathMonitor?

    public init(
        context: ModelContext,
        storage: AssetStorageService = AssetStorageService(),
        syncStatusStore: SyncStatusStore,
        containerIdentifier: String = AppEnvironment.cloudKitContainerIdentifier,
        isCloudKitEnabled: Bool,
        deviceID: String
    ) {
        self.context = context
        self.storage = storage
        self.syncStatusStore = syncStatusStore
        self.containerIdentifier = containerIdentifier
        self.isCloudKitEnabled = isCloudKitEnabled
        self.deviceID = deviceID
    }

    public func startNetworkMonitoring() {
        guard pathMonitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let reachable = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isNetworkReachable = reachable
                if !reachable {
                    self.publishStatus(state: .waitingForNetwork, detail: "Đang ngoại tuyến — mọi dữ liệu cục bộ vẫn dùng bình thường.")
                } else {
                    self.refreshQueueStatus()
                }
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.personal.novanotes.network"))
        self.pathMonitor = monitor
    }

    public func stopNetworkMonitoring() {
        pathMonitor?.cancel()
        pathMonitor = nil
    }

    public func pendingUploads() throws -> [MediaAsset] {
        let descriptor = FetchDescriptor<MediaAsset>(
            predicate: #Predicate<MediaAsset> { $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).filter {
            $0.uploadState == .pendingUpload || $0.uploadState == .failed
        }
    }

    public func pendingDownloads() throws -> [MediaAsset] {
        let descriptor = FetchDescriptor<MediaAsset>(
            predicate: #Predicate<MediaAsset> { $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).filter {
            $0.uploadState == .pendingDownload
        }
    }

    public func refreshQueueStatus() {
        let uploads = (try? pendingUploads().count) ?? 0
        let downloads = (try? pendingDownloads().count) ?? 0

        if !isNetworkReachable {
            publishStatus(state: .waitingForNetwork, uploads: uploads, downloads: downloads, detail: "Đang chờ kết nối mạng để đồng bộ iCloud.")
        } else if !isCloudKitEnabled {
            publishStatus(state: .synced, uploads: 0, downloads: 0, detail: "Chế độ Local-First SQLite đang hoạt động ổn định.")
        } else if uploads > 0 || downloads > 0 {
            publishStatus(state: .pending, uploads: uploads, downloads: downloads, detail: "Có \(uploads + downloads) tệp đang chờ đồng bộ iCloud.")
        } else {
            publishStatus(state: .synced, uploads: 0, downloads: 0, detail: "Mọi dữ liệu và tệp đính kèm đã đồng bộ.")
        }
    }

    /// Processes upload and download queues asynchronously without blocking the UI.
    public func processQueues() async {
        guard isNetworkReachable else {
            publishStatus(state: .waitingForNetwork, detail: "Không có mạng — sẽ tự động thử lại khi trực tuyến.")
            return
        }

        guard isCloudKitEnabled else {
            // Verify local asset integrity even in local-only/Sideload builds
            let verifiedCount = verifyAllLocalChecksums()
            publishStatus(state: .synced, detail: "Đã xác minh toàn vẹn SHA-256 cho \(verifiedCount) tệp cục bộ.")
            return
        }

        let uploads = (try? pendingUploads()) ?? []
        let downloads = (try? pendingDownloads()) ?? []
        publishStatus(state: .syncing, uploads: uploads.count, downloads: downloads.count, detail: "Đang đồng bộ tệp CKAsset với iCloud Private Database…")

        let database = CKContainer(identifier: containerIdentifier).privateCloudDatabase
        var hadFailure = false

        for asset in uploads {
            do {
                try storage.verifyIntegrity(atRelativePath: asset.localRelativePath, expectedSHA256: asset.checksumSHA256)
                asset.uploadState = .uploading
                let fileURL = storage.resolveURL(for: asset.localRelativePath)
                let recordID = CKRecord.ID(recordName: asset.cloudRecordName ?? "MediaAsset-\(asset.id.uuidString)")
                let record = CKRecord(recordType: "NOVAMediaAsset", recordID: recordID)
                record["assetID"] = asset.id.uuidString as NSString
                record["checksumSHA256"] = asset.checksumSHA256 as NSString
                record["syncVersion"] = NSNumber(value: asset.syncVersion)
                record["payload"] = CKAsset(fileURL: fileURL)

                let saved = try await database.save(record)
                asset.cloudRecordName = saved.recordID.recordName
                asset.uploadState = .synced
                asset.retryCount = 0
                asset.lastSyncError = nil
                asset.touch(deviceID: deviceID)
            } catch {
                hadFailure = true
                asset.uploadState = .failed
                asset.retryCount += 1
                asset.lastSyncError = error.localizedDescription
                logger.warning("Asset upload failed for \(asset.id.uuidString): \(error.localizedDescription)")
            }
        }

        for asset in downloads {
            guard let recordName = asset.cloudRecordName else { continue }
            do {
                asset.uploadState = .downloading
                let recordID = CKRecord.ID(recordName: recordName)
                let record = try await database.record(for: recordID)
                if let ckAsset = record["payload"] as? CKAsset,
                   let tempURL = ckAsset.fileURL {
                    let data = try Data(contentsOf: tempURL)
                    let actualHash = AssetStorageService.sha256Hex(of: data)
                    if !asset.checksumSHA256.isEmpty && actualHash.lowercased() != asset.checksumSHA256.lowercased() {
                        throw NOVAError.assetIntegrityMismatch(expectedSHA256: asset.checksumSHA256, actualSHA256: actualHash)
                    }
                    let receipt = try storage.overwriteData(data, atRelativePath: asset.localRelativePath)
                    asset.fileSizeBytes = receipt.fileSizeBytes
                    asset.checksumSHA256 = receipt.checksumSHA256
                    asset.uploadState = .synced
                    asset.retryCount = 0
                    asset.lastSyncError = nil
                    asset.touch(deviceID: deviceID)
                }
            } catch {
                hadFailure = true
                asset.uploadState = .failed
                asset.retryCount += 1
                asset.lastSyncError = error.localizedDescription
            }
        }

        try? context.save()
        if hadFailure {
            publishStatus(state: .failed, detail: "Một số tệp chưa đồng bộ được — hệ thống sẽ tự thử lại.")
        } else {
            publishStatus(state: .synced, lastSynced: Date(), detail: "Đã đồng bộ hoàn tất với iCloud.")
        }
    }

    @discardableResult
    public func verifyAllLocalChecksums() -> Int {
        let descriptor = FetchDescriptor<MediaAsset>(
            predicate: #Predicate<MediaAsset> { $0.isSoftDeleted == false }
        )
        guard let assets = try? context.fetch(descriptor) else { return 0 }
        var validCount = 0
        for asset in assets where !asset.localRelativePath.isEmpty && !asset.checksumSHA256.isEmpty {
            if (try? storage.verifyIntegrity(atRelativePath: asset.localRelativePath, expectedSHA256: asset.checksumSHA256)) != nil {
                validCount += 1
            }
        }
        return validCount
    }

    private func publishStatus(
        state: SyncState,
        uploads: Int = 0,
        downloads: Int = 0,
        lastSynced: Date? = nil,
        detail: String
    ) {
        syncStatusStore.update(SyncStatusSnapshot(
            state: state,
            lastSuccessfulSyncAt: lastSynced ?? syncStatusStore.snapshot.lastSuccessfulSyncAt,
            pendingUploadCount: uploads,
            pendingDownloadCount: downloads,
            statusDetail: detail,
            isCloudKitEnabled: isCloudKitEnabled
        ))
    }
}
