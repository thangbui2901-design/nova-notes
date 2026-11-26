import Foundation
import SwiftData
import AppCore
import DataLayer

/// Idempotently seeds built-in PaperTemplates and default AppSettings.
/// Safe to execute repeatedly across multiple synced iOS/iPadOS devices without duplicating built-in entries.
public enum DefaultDataSeeder {
    private static let logger = AppLogger(category: .persistence)

    public struct BuiltInTemplateSpec: Sendable {
        public let id: UUID
        public let name: String
        public let style: PaperStyleType
        public let paperToneRaw: String
        public let lineSpacing: Double
        public let sortOrder: Int
    }

    /// Deterministic UUIDs prevent duplicate built-in templates when two devices seed independently before first iCloud sync.
    public static let builtInTemplates: [BuiltInTemplateSpec] = [
        BuiltInTemplateSpec(
            id: UUID(uuidString: "10000000-0000-0000-0000-000000000001")!,
            name: "Warm Ivory Ruled",
            style: .ruled,
            paperToneRaw: "ivory",
            lineSpacing: 28,
            sortOrder: 0
        ),
        BuiltInTemplateSpec(
            id: UUID(uuidString: "10000000-0000-0000-0000-000000000002")!,
            name: "Crisp Blank Canvas",
            style: .blank,
            paperToneRaw: "crispWhite",
            lineSpacing: 28,
            sortOrder: 1
        ),
        BuiltInTemplateSpec(
            id: UUID(uuidString: "10000000-0000-0000-0000-000000000003")!,
            name: "Engineering Grid",
            style: .grid,
            paperToneRaw: "ivory",
            lineSpacing: 24,
            sortOrder: 2
        ),
        BuiltInTemplateSpec(
            id: UUID(uuidString: "10000000-0000-0000-0000-000000000004")!,
            name: "Dot Grid Journal",
            style: .dotted,
            paperToneRaw: "ivory",
            lineSpacing: 24,
            sortOrder: 3
        ),
        BuiltInTemplateSpec(
            id: UUID(uuidString: "10000000-0000-0000-0000-000000000005")!,
            name: "Cornell Lecture Sheet",
            style: .cornell,
            paperToneRaw: "warmSepia",
            lineSpacing: 28,
            sortOrder: 4
        )
    ]

    public static let defaultSettingsID = UUID(uuidString: "20000000-0000-0000-0000-000000000001")!

    @MainActor
    public static func seedIfNeeded(in context: ModelContext, deviceID: String) throws {
        var didMutate = false

        let existingTemplates = try context.fetch(FetchDescriptor<PaperTemplate>())
        let existingTemplateIDs = Set(existingTemplates.map(\.id))

        for spec in builtInTemplates where !existingTemplateIDs.contains(spec.id) {
            let template = PaperTemplate(
                id: spec.id,
                name: spec.name,
                style: spec.style,
                paperToneRaw: spec.paperToneRaw,
                lineSpacingPoints: spec.lineSpacing,
                isBuiltIn: true,
                sortOrder: spec.sortOrder,
                deviceID: deviceID
            )
            context.insert(template)
            didMutate = true
        }

        let existingSettings = try context.fetch(FetchDescriptor<AppSettings>())
        if existingSettings.isEmpty {
            let settings = AppSettings(id: defaultSettingsID, deviceID: deviceID)
            context.insert(settings)
            didMutate = true
        }

        if didMutate {
            try context.save()
            logger.info("Seeded default PaperTemplates and AppSettings.")
        }
    }
}
