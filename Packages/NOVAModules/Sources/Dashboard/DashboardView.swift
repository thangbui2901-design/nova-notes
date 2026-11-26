import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer

/// NOVA Notes V2 Home Dashboard styled after the Lavender Pastel design reference.
public struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let deviceID: String
    private let storageModeDescription: String

    @State private var viewModel: DashboardViewModel?
    @State private var userDisplayName: String = "bạn"

    public init(
        router: NavigationRouter,
        deviceID: String,
        storageModeDescription: String
    ) {
        self.router = router
        self.deviceID = deviceID
        self.storageModeDescription = storageModeDescription
    }

    public var body: some View {
        Group {
            if let viewModel {
                content(viewModel: viewModel)
            } else {
                ProgressView("Đang tải không gian học tập…")
            }
        }
        .navigationTitle("Trang chủ")
        .novaCanvasSurface()
        .onAppear {
            loadUserName()
            if viewModel == nil {
                let vm = DashboardViewModel(context: modelContext, deviceID: deviceID)
                vm.reload()
                viewModel = vm
            } else {
                viewModel?.reload()
            }
        }
    }

    @ViewBuilder
    private func content(viewModel: DashboardViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                topSearchBar
                greetingRow(viewModel: viewModel)
                promoFeatureBanner
                quickFoldersSection(viewModel: viewModel)
                recentNotesSection(viewModel: viewModel)

                if !viewModel.bookmarkedPages.isEmpty {
                    bookmarkedSection(viewModel: viewModel)
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
    }

    private var topSearchBar: some View {
        Button {
            router.isSearchPresented = true
        } label: {
            HStack(spacing: NOVASpacing.sm) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(NOVAColors.inkTertiary)
                Text("Tìm kiếm ghi chú, tài liệu PDF, thẻ…")
                    .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkTertiary)
                Spacer()
                NOVABadge(storageModeDescription, systemImage: "icloud", tint: NOVAColors.primaryAccent)
            }
            .padding(.horizontal, NOVASpacing.md)
            .padding(.vertical, NOVASpacing.sm)
            .background(
                Capsule(style: .continuous)
                    .fill(NOVAColors.elevatedSurface)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(NOVAColors.hairlineBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func greetingRow(viewModel: DashboardViewModel) -> some View {
        HStack(alignment: .center, spacing: NOVASpacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Xin chào, \(userDisplayName)! 👋")
                    .novaTextStyle(NOVATypography.displayTitle)
                Text("Chúc bạn có một ngày học tập thật hiệu quả!")
                    .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
            }
            Spacer()
            Button {
                if let page = viewModel.createQuickNote() {
                    router.navigate(to: .noteEditor(page.id))
                }
            } label: {
                Label("Tạo ghi chú mới", systemImage: "plus")
            }
            .buttonStyle(NOVAButtonStyle(variant: .primary))
        }
    }

    private var promoFeatureBanner: some View {
        ZStack {
            RoundedRectangle(cornerRadius: NOVARadius.xl, style: .continuous)
                .fill(NOVAColors.bannerGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: NOVARadius.xl, style: .continuous)
                        .strokeBorder(NOVAColors.primaryAccent.opacity(0.18), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Khám phá viết tay Apple Pencil, ghi chú PDF & NOVA AI!")
                            .novaTextStyle(NOVATypography.sectionTitle)
                        Text("Tóm tắt giáo trình, sinh Flashcard SM-2, Quiz 4 dạng và Sơ đồ tư duy tự động.")
                            .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                    }
                    Spacer()
                    Image(systemName: "sparkles")
                        .font(.system(size: 36))
                        .foregroundStyle(NOVAColors.primaryAccent)
                        .padding(12)
                        .background(Circle().fill(.white.opacity(0.75)))
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: NOVASpacing.xs) {
                        Button("Mở NOVA AI ›") {
                            router.switchSection(.aiAssistant, clearStack: true)
                        }
                        .buttonStyle(NOVAButtonStyle(variant: .secondary))

                        Button("Đọc PDF ›") {
                            router.switchSection(.pdfs, clearStack: true)
                        }
                        .buttonStyle(NOVAButtonStyle(variant: .secondary))

                        Button("Ôn Flashcards ›") {
                            router.switchSection(.study, clearStack: true)
                        }
                        .buttonStyle(NOVAButtonStyle(variant: .secondary))
                    }
                }
            }
            .padding(NOVASpacing.lg)
        }
    }

    private func quickFoldersSection(viewModel: DashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            HStack {
                Text("Thư mục nhanh")
                    .novaTextStyle(NOVATypography.sectionTitle)
                Spacer()
                Button("Xem tất cả ›") {
                    router.switchSection(.subjects, clearStack: true)
                }
                .font(NOVATypography.caption)
                .foregroundStyle(NOVAColors.primaryAccent)
            }

            if viewModel.subjects.isEmpty {
                NOVACard(background: NOVAColors.pastelSky) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Tạo môn học đầu tiên của bạn")
                                .novaTextStyle(NOVATypography.cardTitle)
                            Text("Phân loại Học tập, Ngoại ngữ, Dự án cá nhân gọn gàng theo màu pastel.")
                                .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                        }
                        Spacer()
                        Button("Quản lý thư mục") {
                            router.switchSection(.subjects, clearStack: true)
                        }
                        .buttonStyle(NOVAButtonStyle(variant: .primary))
                    }
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                    ForEach(viewModel.subjects.prefix(4), id: \.id) { subject in
                        let accent = Color(hex: subject.colorHex)
                        let activeNotebooks = (subject.notebooks ?? []).filter { !$0.isSoftDeleted }.count
                        let activePages = (subject.notebooks ?? [])
                            .filter { !$0.isSoftDeleted }
                            .reduce(0) { $0 + ($1.notePages ?? []).filter { !$0.isSoftDeleted }.count }

                        Button {
                            router.navigate(to: .subjectDetail(subject.id))
                        } label: {
                            NOVACard(padding: NOVASpacing.md, background: NOVAColors.pastelSurface(for: subject.colorHex)) {
                                VStack(spacing: NOVASpacing.xs) {
                                    Image(systemName: subject.iconName)
                                        .font(.system(size: 26, weight: .semibold))
                                        .foregroundStyle(accent)
                                        .frame(width: 48, height: 48)
                                        .background(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous).fill(.white.opacity(0.85)))

                                    Text(subject.name)
                                        .novaTextStyle(NOVATypography.cardTitle)
                                        .lineLimit(1)

                                    Text("\(activePages) ghi chú · \(activeNotebooks) sổ")
                                        .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkSecondary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func recentNotesSection(viewModel: DashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            HStack {
                Text("Ghi chú gần đây")
                    .novaTextStyle(NOVATypography.sectionTitle)
                Spacer()
                Button("Xem tất cả ›") {
                    router.switchSection(.notebooks, clearStack: true)
                }
                .font(NOVATypography.caption)
                .foregroundStyle(NOVAColors.primaryAccent)
            }

            if viewModel.recentPages.isEmpty {
                NOVAEmptyStateView(
                    systemImage: "square.and.pencil",
                    title: "Bắt đầu trang ghi chú đầu tiên",
                    message: "Bấm '+ Tạo ghi chú mới' để viết chữ, vẽ bằng Apple Pencil hoặc gắn thẻ ôn tập.",
                    actionTitle: "Tạo ghi chú mới"
                ) {
                    if let page = viewModel.createQuickNote() {
                        router.navigate(to: .noteEditor(page.id))
                    }
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                    ForEach(viewModel.recentPages.prefix(6), id: \.id) { page in
                        let pattern = NOVAPaperPattern(rawValue: page.paperTemplate?.styleRaw ?? "ruled") ?? .ruled
                        let tone = NOVAPaperTone(rawValue: page.paperTemplate?.paperToneRaw ?? "ivory") ?? .ivory

                        Button {
                            router.navigate(to: .noteEditor(page.id))
                        } label: {
                            NOVACard(padding: NOVASpacing.sm) {
                                VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                                    ZStack(alignment: .topLeading) {
                                        PaperCanvasBackground(pattern: pattern, tone: tone, lineSpacing: 15)
                                            .frame(height: 92)
                                            .clipShape(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                                                    .strokeBorder(NOVAColors.hairlineBorder, lineWidth: 1)
                                            )

                                        Text(page.plainTextContent.isEmpty ? "Chưa có nội dung…" : page.plainTextContent)
                                            .font(NOVATypography.micro)
                                            .foregroundStyle(tone.isDarkPaper ? Color.white.opacity(0.85) : NOVAColors.inkPrimary.opacity(0.82))
                                            .lineLimit(4)
                                            .padding(8)
                                    }

                                    Text(page.title)
                                        .novaTextStyle(NOVATypography.cardTitle)
                                        .lineLimit(1)

                                    HStack {
                                        Text(page.notebook?.title ?? "Sổ tay")
                                            .lineLimit(1)
                                        Spacer()
                                        Text(page.updatedAt, style: .relative)
                                    }
                                    .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func bookmarkedSection(viewModel: DashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            Text("Yêu thích & Đánh dấu")
                .novaTextStyle(NOVATypography.sectionTitle)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NOVASpacing.sm) {
                    ForEach(viewModel.bookmarkedPages, id: \.id) { page in
                        Button {
                            router.navigate(to: .noteEditor(page.id))
                        } label: {
                            NOVACard(padding: NOVASpacing.sm, background: NOVAColors.pastelHoney) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Image(systemName: "bookmark.fill")
                                            .foregroundStyle(NOVAColors.reviewAmber)
                                        Text(page.title)
                                            .novaTextStyle(NOVATypography.cardTitle)
                                            .lineLimit(1)
                                    }
                                    Text(page.notebook?.title ?? "Sổ tay")
                                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                }
                                .frame(width: 210, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func loadUserName() {
        let desc = FetchDescriptor<UserPreference>(
            predicate: #Predicate<UserPreference> { $0.isSoftDeleted == false && $0.key == "profile.displayName" }
        )
        if let pref = try? modelContext.fetch(desc).first, !pref.value.isEmpty {
            userDisplayName = pref.value
        }
    }
}
