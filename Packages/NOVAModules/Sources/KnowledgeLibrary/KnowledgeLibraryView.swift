import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import Persistence
import NoteEngine
import PDFEngine
import AnalyticsEngine

/// Unified Knowledge Library, Learning Analytics Dashboard, AI Archive, and Soft-Delete Trash Recovery.
public struct KnowledgeLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let deviceID: String

    @State private var selectedSegment: LibrarySegment = .analytics
    @State private var analytics: LearningAnalyticsSnapshot?
    @State private var summaries: [AISummary] = []
    @State private var allNotes: [NotePage] = []
    @State private var trashedSubjects: [Subject] = []
    @State private var trashedNotes: [NotePage] = []

    public enum LibrarySegment: String, CaseIterable, Identifiable {
        case analytics = "Thống kê"
        case notes = "Tất cả ghi chú"
        case aiArchive = "Tóm tắt AI"
        case trash = "Thùng rác"
        public var id: String { rawValue }
    }

    public init(router: NavigationRouter, deviceID: String) {
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        VStack(spacing: 0) {
            Picker("Thư viện", selection: $selectedSegment) {
                ForEach(LibrarySegment.allCases) { seg in
                    Text(seg.rawValue).tag(seg)
                }
            }
            .pickerStyle(.segmented)
            .padding(NOVASpacing.md)
            .background(NOVAColors.elevatedSurface)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                    switch selectedSegment {
                    case .analytics: analyticsSection
                    case .notes: allNotesSection
                    case .aiArchive: aiArchiveSection
                    case .trash: trashSection
                    }
                }
                .padding(.vertical, NOVASpacing.lg)
                .novaAdaptiveContainer()
            }
        }
        .navigationTitle("Thư viện & Thống kê")
        .novaCanvasSurface()
        .onAppear(perform: reload)
    }

    @ViewBuilder
    private var analyticsSection: some View {
        if let stats = analytics {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                kpiCard("Chuỗi ngày học", "\(stats.currentStreakDays) ngày", icon: "flame.fill", bg: NOVAColors.pastelHoney, tint: NOVAColors.reviewAmber)
                kpiCard("Học 7 ngày qua", "\(stats.totalStudyMinutes7Days) phút", icon: "clock.fill", bg: NOVAColors.pastelSky, tint: NOVAColors.focusTeal)
                kpiCard("Độ nhớ Flashcard", "\(Int(stats.flashcardRetentionPercent.rounded()))%", icon: "brain.head.profile", bg: NOVAColors.pastelMint, tint: NOVAColors.masterySage)
                kpiCard("Điểm Quiz TB", "\(Int(stats.averageQuizScore.rounded()))%", icon: "checkmark.seal.fill", bg: NOVAColors.pastelLavender, tint: NOVAColors.primaryAccent)
                kpiCard("Ghi chú / PDF", "\(stats.totalNotesCount) / \(stats.totalPDFCount)", icon: "books.vertical.fill", bg: NOVAColors.pastelRose, tint: NOVAColors.aiAccent)
                kpiCard("Tóm tắt AI", "\(stats.totalSummariesCount)", icon: "sparkles", bg: NOVAColors.pastelLime, tint: NOVAColors.masterySage)
            }

            NOVACard {
                VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                    Text("Dung lượng kho tài liệu cục bộ")
                        .novaTextStyle(NOVATypography.cardTitle)
                    Text(ByteCountFormatter.string(fromByteCount: stats.totalStorageBytes, countStyle: .file))
                        .novaTextStyle(NOVATypography.sectionTitle, color: NOVAColors.primaryAccent)
                    Text("Bao gồm PDF giáo trình, nét vẽ Apple Pencil, bản ghi âm bài giảng và bản sao lưu JSON.")
                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                }
            }
        }
    }

    private func kpiCard(_ title: String, _ value: String, icon: String, bg: Color, tint: Color) -> some View {
        NOVACard(padding: NOVASpacing.sm, background: bg) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                Text(value).novaTextStyle(NOVATypography.sectionTitle)
                Text(title).novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var allNotesSection: some View {
        if allNotes.isEmpty {
            NOVAEmptyStateView(systemImage: "doc.text", title: "Chưa có ghi chú", message: "Tạo ghi chú mới trong Trang chủ hoặc Sổ tay để bắt đầu xây dựng kho tri thức.")
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                ForEach(allNotes, id: \.id) { note in
                    Button {
                        router.navigate(to: .noteEditor(note.id))
                    } label: {
                        NOVACard(padding: NOVASpacing.sm) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(note.title).novaTextStyle(NOVATypography.cardTitle).lineLimit(1)
                                Text(note.plainTextContent.isEmpty ? "Trang trống…" : note.plainTextContent)
                                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                    .lineLimit(3)
                                HStack {
                                    Text(note.notebook?.title ?? "Sổ tay")
                                    Spacer()
                                    Text(note.updatedAt, style: .date)
                                }
                                .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var aiArchiveSection: some View {
        if summaries.isEmpty {
            NOVAEmptyStateView(systemImage: "sparkles", title: "Chưa có Tóm tắt AI", message: "Sử dụng tab NOVA AI để tạo bản tóm tắt có trích dẫn nguồn từ ghi chú hoặc giáo trình PDF.")
        } else {
            VStack(spacing: NOVASpacing.sm) {
                ForEach(summaries, id: \.id) { summary in
                    NOVACard(isAIGenerated: true) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                AIGeneratedBadge(isOnDevice: true)
                                Spacer()
                                Button(role: .destructive) {
                                    summary.markSoftDeleted(deviceID: deviceID)
                                    try? modelContext.save()
                                    reload()
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                }
                            }
                            Text(summary.title).novaTextStyle(NOVATypography.cardTitle)
                            Text(summary.summaryMarkdown).novaTextStyle(NOVATypography.callout)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var trashSection: some View {
        if trashedSubjects.isEmpty && trashedNotes.isEmpty {
            NOVAEmptyStateView(systemImage: "trash", title: "Thùng rác trống", message: "Các mục bị xoá mềm sẽ được giữ an toàn tại đây để bạn khôi phục bất cứ lúc nào.")
        } else {
            VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                ForEach(trashedSubjects, id: \.id) { subject in
                    NOVACard(padding: NOVASpacing.sm) {
                        HStack {
                            Label(subject.name, systemImage: "folder")
                            Spacer()
                            Button("Khôi phục") {
                                try? SoftDeleteService.restore(subject: subject, restoreChildren: true, deviceID: deviceID, in: modelContext)
                                reload()
                            }
                            .buttonStyle(NOVAButtonStyle(variant: .secondary))
                        }
                    }
                }
                ForEach(trashedNotes, id: \.id) { note in
                    NOVACard(padding: NOVASpacing.sm) {
                        HStack {
                            Label(note.title, systemImage: "doc.text")
                            Spacer()
                            Button("Khôi phục") {
                                note.restoreFromSoftDelete(deviceID: deviceID)
                                try? modelContext.save()
                                reload()
                            }
                            .buttonStyle(NOVAButtonStyle(variant: .secondary))
                        }
                    }
                }
            }
        }
    }

    private func reload() {
        let analyticsService = LearningAnalyticsService(context: modelContext)
        analytics = try? analyticsService.computeSnapshot()

        allNotes = (try? modelContext.fetch(
            FetchDescriptor<NotePage>(
                predicate: #Predicate<NotePage> { $0.isSoftDeleted == false },
                sortBy: [SortDescriptor(\NotePage.updatedAt, order: .reverse)]
            )
        )) ?? []

        summaries = (try? modelContext.fetch(
            FetchDescriptor<AISummary>(
                predicate: #Predicate<AISummary> { $0.isSoftDeleted == false },
                sortBy: [SortDescriptor(\AISummary.updatedAt, order: .reverse)]
            )
        )) ?? []

        trashedSubjects = (try? modelContext.fetch(
            FetchDescriptor<Subject>(predicate: #Predicate<Subject> { $0.isSoftDeleted == true })
        )) ?? []

        trashedNotes = (try? modelContext.fetch(
            FetchDescriptor<NotePage>(predicate: #Predicate<NotePage> { $0.isSoftDeleted == true })
        )) ?? []
    }
}
