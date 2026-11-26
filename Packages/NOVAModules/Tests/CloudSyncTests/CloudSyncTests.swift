import Testing
import Foundation
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence
@testable import AssetManagement
@testable import CloudSync

@Suite("CloudSync Conflict Detection, Retry & Backup/Restore Tests", .serialized)
struct CloudSyncTests {
    @Test("Exponential backoff retry delay grows monotonically and caps safely")
    func retryBackoffPolicy() {
        #expect(SyncConflictAndRetryPolicy.retryDelaySeconds(forAttempt: 1) == 2.0)
        #expect(SyncConflictAndRetryPolicy.retryDelaySeconds(forAttempt: 2) == 4.0)
        #expect(SyncConflictAndRetryPolicy.retryDelaySeconds(forAttempt: 4) == 16.0)
        #expect(SyncConflictAndRetryPolicy.retryDelaySeconds(forAttempt: 20, maxDelaySeconds: 300) == 300.0)
    }

    @Test("ConflictDetector flags divergent edits from two devices and ignores same-device updates")
    func multiDeviceConflictDetection() {
        let id = UUID()
        let t1 = Date()
        let t2 = t1.addingTimeInterval(30)

        let conflict = SyncConflictAndRetryPolicy.detectConflict(
            entityType: "NotePage",
            entityID: id,
            localVersion: 3,
            remoteVersion: 3,
            localUpdatedAt: t1,
            remoteUpdatedAt: t2,
            localDeviceID: "ipad-pro",
            remoteDeviceID: "iphone-16"
        )
        #expect(conflict != nil)

        let sameDevice = SyncConflictAndRetryPolicy.detectConflict(
            entityType: "NotePage",
            entityID: id,
            localVersion: 3,
            remoteVersion: 3,
            localUpdatedAt: t1,
            remoteUpdatedAt: t2,
            localDeviceID: "ipad-pro",
            remoteDeviceID: "ipad-pro"
        )
        #expect(sameDevice == nil)
    }

    @Test("BackupRestoreService exports SHA-256 verified snapshot and restores deleted data into a fresh store")
    @MainActor
    func backupVerifyAndRestore() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("nova-backup-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let storage = AssetStorageService(baseDirectoryURL: tempDir)

        // Store 1: create data and back up
        let controller1 = try PersistenceController(preferredMode: .inMemory)
        try controller1.performStartupMaintenance()
        let ctx1 = controller1.container.mainContext
        let subject = Subject(name: "Vật lý", deviceID: "ipad-1")
        ctx1.insert(subject)
        let nb = Notebook(title: "Cơ học", deviceID: "ipad-1")
        ctx1.insert(nb)
        nb.subject = subject
        nb.subjectID = subject.id
        let page = NotePage(title: "Động lượng", plainTextContent: "p = m * v", markdownContent: "p = m * v", deviceID: "ipad-1")
        ctx1.insert(page)
        page.notebook = nb
        page.notebookID = nb.id
        try ctx1.save()

        let backupService1 = BackupRestoreService(context: ctx1, storage: storage, deviceID: "ipad-1")
        let record = try backupService1.createLocalBackup(label: "Test Snapshot")
        try backupService1.verifyBackupIntegrity(record)

        // Store 2: clean empty store restores from same archive file
        let controller2 = try PersistenceController(preferredMode: .inMemory)
        try controller2.performStartupMaintenance()
        let ctx2 = controller2.container.mainContext
        let backupService2 = BackupRestoreService(context: ctx2, storage: storage, deviceID: "iphone-2")
        let restoredCount = try backupService2.restoreBackup(record)
        #expect(restoredCount == 3)

        let restoredSubjects = try ctx2.fetch(FetchDescriptor<Subject>())
        #expect(restoredSubjects.first?.name == "Vật lý")
    }
}
