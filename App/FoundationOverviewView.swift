import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import Persistence

/// Phase 1 live diagnostics, SwiftData-backed Paper Template viewer, and Design System verification workspace.
struct FoundationOverviewView: View {
    let persistenceController: PersistenceController

    @Query(
        filter: #Predicate<PaperTemplate> { $0.isSoftDeleted == false },
        sort: \PaperTemplate.sortOrder
    )
    private var paperTemplates: [PaperTemplate]

    @Query(filter: #Predicate<Subject> { $0.isSoftDeleted == false })
    private var subjects: [Subject]

    @State private var selectedTone: NOVAPaperTone = .ivory

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                headerSection
                architectureMetricsGrid
                paperTemplateGallery
                designLanguageVerificationCard
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
        .navigationTitle("NOVA Notes")
        .novaCanvasSurface()
    }

    private var headerSection: some View {
        NOVACard {
            VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                HStack {
                    NOVABadge("Phase 1 · Foundation", systemImage: "checkmark.seal", tint: NOVAColors.masterySage)
                    AIGeneratedBadge(isOnDevice: persistenceController.environment.supportsOnDeviceFoundationModels)
                    Spacer()
                }
                Text("Personal AI Learning Ecosystem")
                    .novaTextStyle(NOVATypography.displayTitle)
                Text("Local-first SwiftData persistence with CloudKit-compatible schema (32 models), adaptive iPad/iPhone navigation, and NOVA Design System.")
                    .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
            }
        }
    }

    private var architectureMetricsGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
            metricTile(
                title: "SwiftData Schema",
                value: "V1 · \(NOVASchemaV1.models.count) Models",
                detail: "Zero unique constraints · CloudKit ready",
                tint: NOVAColors.primaryAccent
            )
            metricTile(
                title: "Storage Mode",
                value: storageModeLabel,
                detail: persistenceController.fallbackReason ?? "Local SQLite operational offline",
                tint: NOVAColors.focusTeal
            )
            metricTile(
                title: "Built-In Templates",
                value: "\(paperTemplates.count) Templates",
                detail: "Seeded idempotently in SwiftData",
                tint: NOVAColors.reviewAmber
            )
            metricTile(
                title: "Active Subjects",
                value: "\(subjects.count)",
                detail: "Workspace CRUD begins in Phase 2",
                tint: NOVAColors.masterySage
            )
        }
    }

    private var paperTemplateGallery: some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            HStack {
                Text("Live Paper Canvas Templates")
                    .novaTextStyle(NOVATypography.sectionTitle)
                Spacer()
                Picker("Paper Tone", selection: $selectedTone) {
                    ForEach(NOVAPaperTone.allCases) { tone in
                        Text(tone.displayName).tag(tone)
                    }
                }
                .pickerStyle(.menu)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                ForEach(paperTemplates, id: \.id) { template in
                    NOVACard(padding: NOVASpacing.sm) {
                        VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                            PaperCanvasBackground(
                                pattern: NOVAPaperPattern(rawValue: template.styleRaw) ?? .ruled,
                                tone: selectedTone,
                                lineSpacing: CGFloat(template.lineSpacingPoints) * 0.65
                            )
                            .frame(height: 120)
                            .clipShape(RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous)
                                    .strokeBorder(NOVAColors.hairlineBorder, lineWidth: 1)
                            )

                            Text(template.name)
                                .novaTextStyle(NOVATypography.cardTitle)
                            Text("\(template.style.rawValue.capitalized) · \(Int(template.lineSpacingPoints))pt")
                                .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                        }
                    }
                }
            }
        }
    }

    private var designLanguageVerificationCard: some View {
        NOVACard(isAIGenerated: false) {
            VStack(alignment: .leading, spacing: NOVASpacing.md) {
                Text("Typography & Multilingual Legibility")
                    .novaTextStyle(NOVATypography.sectionTitle)

                Text("Vietnamese diacritic check: Hệ sinh thái học tập cá nhân thông minh — tóm tắt tài liệu, ghi chú bằng Apple Pencil và ôn tập lặp lại ngắt quãng.")
                    .novaTextStyle(
                        NOVATypography.editorialBody,
                        color: NOVAColors.inkPrimary,
                        lineSpacing: NOVATypography.comfortableLineSpacing
                    )

                NOVACard(padding: NOVASpacing.sm, isAIGenerated: true) {
                    VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                        AIGeneratedBadge(isOnDevice: true)
                        Text("AI-generated study materials are visually separated using NOVA Iris surfaces so original personal notes and AI outputs are never confused.")
                            .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkPrimary)
                    }
                }
            }
        }
    }

    private func metricTile(title: String, value: String, detail: String, tint: Color) -> some View {
        NOVACard {
            VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                Text(title)
                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                Text(value)
                    .novaTextStyle(NOVATypography.sectionTitle, color: tint)
                Text(detail)
                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkTertiary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var storageModeLabel: String {
        switch persistenceController.activeMode {
        case .cloudKitPrivate: return "iCloud Private"
        case .localOnly: return "Local SQLite"
        case .inMemory: return "In-Memory"
        }
    }
}

/// Live SwiftData-backed Phase 1 Settings screen (privacy, AI consent guard, paper defaults, Pomodoro defaults).
struct FoundationSettingsView: View {
    let persistenceController: PersistenceController

    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<AppSettings> { $0.isSoftDeleted == false })
    private var allSettings: [AppSettings]

    @State private var saveErrorMessage: String?

    var body: some View {
        Form {
            if let settings = allSettings.first {
                SwiftUI.Section("Privacy & AI Execution") {
                    Toggle("Prefer On-Device AI (Foundation Models)", isOn: Binding(
                        get: { settings.preferOnDeviceAI },
                        set: { newValue in
                            settings.preferOnDeviceAI = newValue
                            persistChanges(settings)
                        }
                    ))

                    Toggle("Allow External AI Providers (Explicit Opt-In)", isOn: Binding(
                        get: { settings.externalAIConsentGranted },
                        set: { newValue in
                            settings.externalAIConsentGranted = newValue
                            settings.externalAIConsentDate = newValue ? Date() : nil
                            persistChanges(settings)
                        }
                    ))

                    if settings.externalAIConsentGranted, let consentedAt = settings.externalAIConsentDate {
                        LabeledContent("Consent Recorded") {
                            Text(consentedAt, style: .date)
                        }
                    } else {
                        Text("Private notebooks, PDFs, and recordings will never leave your device without explicit consent.")
                            .font(NOVATypography.caption)
                            .foregroundStyle(NOVAColors.inkSecondary)
                    }
                }

                SwiftUI.Section("Study & Paper Defaults") {
                    Stepper(
                        "Focus Session: \(settings.defaultStudyPomodoroMinutes) min",
                        value: Binding(
                            get: { settings.defaultStudyPomodoroMinutes },
                            set: { newValue in
                                settings.defaultStudyPomodoroMinutes = newValue
                                persistChanges(settings)
                            }
                        ),
                        in: 10...90,
                        step: 5
                    )

                    Picker("Default Paper Tone", selection: Binding(
                        get: { NOVAPaperTone(rawValue: settings.defaultPaperToneRaw) ?? .ivory },
                        set: { newValue in
                            settings.defaultPaperToneRaw = newValue.rawValue
                            persistChanges(settings)
                        }
                    )) {
                        ForEach(NOVAPaperTone.allCases) { tone in
                            Text(tone.displayName).tag(tone)
                        }
                    }

                    Picker("Preferred Language", selection: Binding(
                        get: { settings.preferredLanguageCode },
                        set: { newValue in
                            settings.preferredLanguageCode = newValue
                            persistChanges(settings)
                        }
                    )) {
                        Text("English").tag("en")
                        Text("Tiếng Việt").tag("vi")
                    }
                }

                SwiftUI.Section("Synchronization & Device") {
                    LabeledContent("CloudKit Container", value: AppEnvironment.cloudKitContainerIdentifier)
                    LabeledContent("Device ID", value: String(persistenceController.environment.deviceID.prefix(12)))
                    LabeledContent("Schema Version", value: "V\(AppEnvironment.schemaVersion)")
                }
            } else {
                Text("Initializing settings...")
                    .foregroundStyle(NOVAColors.inkSecondary)
            }

            if let saveErrorMessage {
                SwiftUI.Section {
                    Text(saveErrorMessage)
                        .foregroundStyle(NOVAColors.urgentCoral)
                }
            }
        }
        .navigationTitle("Settings")
    }

    private func persistChanges(_ settings: AppSettings) {
        settings.touch(deviceID: persistenceController.environment.deviceID)
        do {
            try modelContext.save()
            saveErrorMessage = nil
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }
}
