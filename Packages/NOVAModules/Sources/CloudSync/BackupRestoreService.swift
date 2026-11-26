import Foundation
import SwiftData
import AppCore
import DataLayer
import AssetManagement

/// JSON backup snapshot format with SHA-256 verification for safe local archive & restore.
public struct NOVABackupPayload: Codable, Sendable {
    public struct SubjectDTO: Codable, Sendable {
        public let id: UUID
        public let name: String
        public let detail: String
        public let colorHex: String
        public let iconName: String
    }
    public struct NotebookDTO: Codable, Sendable {
        public let id: UUID
        public let title: String
        public let subtitle: String
        public let coverColorHex: String
        public let subjectID: UUID?
    }
    public struct NotePageDTO: Codable, Sendable {
        public let id: UUID
        public let title: String
        public let pageIndex: Int
        public let markdownContent: String
        public let notebookID: UUID?
    }

    public let schemaVersion: Int
    public let exportedAt: Date
    public let subjects: [SubjectDTO]
    public let notebooks: [NotebookDTO]
    public let notePages: [NotePageDTO]
}

@MainActor
public final class BackupRestoreService {
    private let context: ModelContext
    private let storage: AssetStorageService
    private let deviceID: String

    public init(context: ModelContext, storage: AssetStorageService = AssetStorageService(), deviceID: String) {
        self.context = context
        self.storage = storage
        self.deviceID = deviceID
    }

    @discardableResult
    public func createLocalBackup(label: String = "Bản sao lưu thủ công") throws -> BackupRecord {
        let subjects = try context.fetch(FetchDescriptor<Subject>(predicate: #Predicate<Subject> { $0.isSoftDeleted == false }))
        let notebooks = try context.fetch(FetchDescriptor<Notebook>(predicate: #Predicate<Notebook> { $0.isSoftDeleted == false }))
        let pages = try context.fetch(FetchDescriptor<NotePage>(predicate: #Predicate<NotePage> { $0.isSoftDeleted == false }))

        let payload = NOVABackupPayload(
            schemaVersion: AppEnvironment.schemaVersion,
            exportedAt: Date(),
            subjects: subjects.map { .init(id: $0.id, name: $0.name, detail: $0.detail, colorHex: $0.colorHex, iconName: $0.iconName) },
            notebooks: notebooks.map { .init(id: $0.id, title: $0.title, subtitle: $0.subtitle, coverColorHex: $0.coverColorHex, subjectID: $0.subject?.id ?? $0.subjectID) },
            notePages: pages.map { .init(id: $0.id, title: $0.title, pageIndex: $0.pageIndex, markdownContent: $0.markdownContent, notebookID: $0.notebook?.id ?? $0.notebookID) }
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(payload)

        let receipt = try storage.saveData(data, fileName: "nova_backup_\(Int(Date().timeIntervalSince1970)).json", in: .backups)
        let record = BackupRecord(
            label: label,
            format: .jsonExport,
            archiveRelativePath: receipt.relativePath,
            checksumSHA256: receipt.checksumSHA256,
            totalBytes: receipt.fileSizeBytes,
            deviceID: deviceID
        )
        record.recordCountSummary = "\(subjects.count) môn · \(notebooks.count) sổ tay · \(pages.count) trang"
        context.insert(record)
        try context.save()
        return record
    }

    public func verifyBackupIntegrity(_ record: BackupRecord) throws {
        try storage.verifyIntegrity(atRelativePath: record.archiveRelativePath, expectedSHA256: record.checksumSHA256)
    }

    @discardableResult
    public func restoreBackup(_ record: BackupRecord) throws -> Int {
        try verifyBackupIntegrity(record)
        let data = try storage.readData(atRelativePath: record.archiveRelativePath)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(NOVABackupPayload.self, from: data)

        let existingSubjectIDs = Set(try context.fetch(FetchDescriptor<Subject>()).map(\.id))
        let existingNotebookIDs = Set(try context.fetch(FetchDescriptor<Notebook>()).map(\.id))
        let existingPageIDs = Set(try context.fetch(FetchDescriptor<NotePage>()).map(\.id))

        var restored = 0
        var subjectsByID: [UUID: Subject] = [:]
        for dto in payload.subjects where !existingSubjectIDs.contains(dto.id) {
            let s = Subject(id: dto.id, name: dto.name, detail: dto.detail, colorHex: dto.colorHex, iconName: dto.iconName, deviceID: deviceID)
            context.insert(s)
            subjectsByID[s.id] = s
            restored += 1
        }

        var notebooksByID: [UUID: Notebook] = [:]
        for dto in payload.notebooks where !existingNotebookIDs.contains(dto.id) {
            let nb = Notebook(id: dto.id, title: dto.title, subtitle: dto.subtitle, coverColorHex: dto.coverColorHex, deviceID: deviceID)
            context.insert(nb)
            if let sID = dto.subjectID {
                nb.subjectID = sID
                nb.subject = subjectsByID[sID]
            }
            notebooksByID[nb.id] = nb
            restored += 1
        }

        for dto in payload.notePages where !existingPageIDs.contains(dto.id) {
            let page = NotePage(id: dto.id, title: dto.title, pageIndex: dto.pageIndex, plainTextContent: dto.markdownContent, markdownContent: dto.markdownContent, deviceID: deviceID)
            context.insert(page)
            if let nbID = dto.notebookID {
                page.notebookID = nbID
                page.notebook = notebooksByID[nbID]
            }
            restored += 1
        }

        try context.save()
        return restored
    }

    public func fetchBackupHistory() throws -> [BackupRecord] {
        let descriptor = FetchDescriptor<BackupRecord>(
            predicate: #Predicate<BackupRecord> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\BackupRecord.createdAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }
}
