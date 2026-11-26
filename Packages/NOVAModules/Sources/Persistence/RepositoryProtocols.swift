import Foundation
import SwiftData
import AppCore
import DataLayer

/// Base repository helpers providing consistent soft-delete filtering and version stamping.
@MainActor
public final class SubjectRepository {
    private let context: ModelContext
    private let deviceID: String

    public init(context: ModelContext, deviceID: String) {
        self.context = context
        self.deviceID = deviceID
    }

    public func fetchActiveSubjects() throws -> [Subject] {
        let descriptor = FetchDescriptor<Subject>(
            predicate: #Predicate<Subject> { $0.isSoftDeleted == false && $0.isArchived == false },
            sortBy: [
                SortDescriptor(\Subject.sortOrder, order: .forward),
                SortDescriptor(\Subject.updatedAt, order: .reverse)
            ]
        )
        return try context.fetch(descriptor).sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    @discardableResult
    public func createSubject(
        name: String,
        detail: String = "",
        colorHex: String = "#2563EB",
        iconName: String = "book.closed"
    ) throws -> Subject {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Subject Name", message: "Subject name cannot be empty.")
        }

        let currentCount = try fetchActiveSubjects().count
        let subject = Subject(
            name: trimmed,
            detail: detail.trimmingCharacters(in: .whitespacesAndNewlines),
            colorHex: colorHex,
            iconName: iconName,
            sortOrder: currentCount,
            deviceID: deviceID
        )
        context.insert(subject)
        try context.save()
        return subject
    }

    public func updateSubject(
        _ subject: Subject,
        name: String,
        detail: String,
        colorHex: String,
        iconName: String,
        isPinned: Bool
    ) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Subject Name", message: "Subject name cannot be empty.")
        }
        subject.name = trimmed
        subject.detail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        subject.colorHex = HexColorValidator.normalizedHex(colorHex)
        subject.iconName = iconName
        subject.isPinned = isPinned
        subject.touch(deviceID: deviceID)
        try context.save()
    }

    public func softDelete(_ subject: Subject) throws {
        try SoftDeleteService.softDelete(subject: subject, cascadeToChildren: true, deviceID: deviceID, in: context)
    }
}

@MainActor
public final class PaperTemplateRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func fetchActiveTemplates() throws -> [PaperTemplate] {
        let descriptor = FetchDescriptor<PaperTemplate>(
            predicate: #Predicate<PaperTemplate> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\PaperTemplate.sortOrder, order: .forward)]
        )
        return try context.fetch(descriptor)
    }
}

@MainActor
public final class AppSettingsRepository {
    private let context: ModelContext
    private let deviceID: String

    public init(context: ModelContext, deviceID: String) {
        self.context = context
        self.deviceID = deviceID
    }

    public func fetchOrCreateSettings() throws -> AppSettings {
        let descriptor = FetchDescriptor<AppSettings>(
            predicate: #Predicate<AppSettings> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\AppSettings.createdAt, order: .forward)]
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }
        let created = AppSettings(id: DefaultDataSeeder.defaultSettingsID, deviceID: deviceID)
        context.insert(created)
        try context.save()
        return created
    }

    public func updateAIConsent(
        allowExternalCloudAI: Bool,
        providerName: String
    ) throws {
        let settings = try fetchOrCreateSettings()
        settings.externalAIConsentGranted = allowExternalCloudAI
        settings.externalAIConsentDate = allowExternalCloudAI ? Date() : nil
        settings.externalAIProviderName = allowExternalCloudAI ? providerName : ""
        settings.touch(deviceID: deviceID)
        try context.save()
    }
}
