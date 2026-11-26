import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer

/// Connected personal learning Dashboard backed by live SwiftData repositories.
public struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable private var router: NavigationRouter
    private let deviceID: String
    private let storageModeDescription: String

    @State private var viewModel: DashboardViewModel?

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
                ProgressView("Loading workspace…")
            }
        }
        .navigationTitle("Dashboard")
        .novaCanvasSurface()
        .onAppear {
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
                heroHeader(viewModel: viewModel)
                statsGrid(viewModel: viewModel)

                if let errorMessage = viewModel.errorMessage {
                    NOVABadge(errorMessage, systemImage: "exclamationmark.triangle", tint: NOVAColors.urgentCoral)
                }

                if !viewModel.pinnedSubjects.isEmpty {
                    pinnedSubjectsSection(viewModel: viewModel)
                }

                recentNotesSection(viewModel: viewModel)

                if !viewModel.bookmarkedPages.isEmpty {
                    bookmarkedSection(viewModel: viewModel)
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
    }

    private func heroHeader(viewModel: DashboardViewModel) -> some View {
        NOVACard {
            VStack(alignment: .leading, spacing: NOVASpacing.md) {
                HStack(spacing: NOVASpacing.xs) {
                    NOVABadge("NOVA Notes V2", systemImage: "sparkles", tint: NOVAColors.primaryAccent)
                    NOVABadge(storageModeDescription, systemImage: "externaldrive", tint: NOVAColors.focusTeal)
                    Spacer()
                }

                VStack(alignment: .leading, spacing: NOVASpacing.xxs) {
                    Text(viewModel.greetingTitle)
                        .novaTextStyle(NOVATypography.displayTitle)
                    Text("Your personal local-first learning workspace. Capture notes, organize subjects, and search everything offline.")
                        .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                }

                HStack(spacing: NOVASpacing.sm) {
                    Button {
                        if let page = viewModel.createQuickNote() {
                            router.navigate(to: .noteEditor(page.id))
                        }
                    } label: {
                        Label("Quick Note", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .primary))

                    Button {
                        router.switchSection(.subjects, clearStack: true)
                    } label: {
                        Label("Subjects", systemImage: "folder")
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .secondary))

                    Button {
                        router.isSearchPresented = true
                    } label: {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .secondary))
                }
            }
        }
    }

    private func statsGrid(viewModel: DashboardViewModel) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
            statTile(title: "Subjects", value: "\(viewModel.subjects.count)", icon: "folder", tint: NOVAColors.primaryAccent)
            statTile(title: "Notebooks", value: "\(viewModel.notebooks.count)", icon: "book.closed", tint: NOVAColors.focusTeal)
            statTile(title: "Note Pages", value: "\(viewModel.totalNotePageCount)", icon: "doc.text", tint: NOVAColors.masterySage)
            statTile(title: "Bookmarks", value: "\(viewModel.bookmarkedPages.count)", icon: "bookmark.fill", tint: NOVAColors.reviewAmber)
            statTile(title: "Tags", value: "\(viewModel.totalTagCount)", icon: "tag", tint: NOVAColors.aiAccent)
        }
    }

    private func statTile(title: String, value: String, icon: String, tint: Color) -> some View {
        NOVACard(padding: NOVASpacing.sm) {
            HStack(spacing: NOVASpacing.sm) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(tint.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .novaTextStyle(NOVATypography.sectionTitle)
                    Text(title)
                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                }
                Spacer()
            }
        }
    }

    private func pinnedSubjectsSection(viewModel: DashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            Text("Pinned Subjects")
                .novaTextStyle(NOVATypography.sectionTitle)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                ForEach(viewModel.pinnedSubjects, id: \.id) { subject in
                    let accent = Color(hex: subject.colorHex)
                    Button {
                        router.navigate(to: .subjectDetail(subject.id))
                    } label: {
                        NOVACard(padding: NOVASpacing.sm) {
                            HStack(spacing: NOVASpacing.sm) {
                                Image(systemName: subject.iconName)
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous).fill(accent))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(subject.name)
                                        .novaTextStyle(NOVATypography.cardTitle)
                                        .lineLimit(1)
                                    Text("\((subject.notebooks ?? []).filter { !$0.isSoftDeleted }.count) notebooks")
                                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                }
                                Spacer()
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func recentNotesSection(viewModel: DashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            HStack {
                Text("Recent Notes")
                    .novaTextStyle(NOVATypography.sectionTitle)
                Spacer()
                Button("All Notebooks") {
                    router.switchSection(.notebooks, clearStack: true)
                }
                .font(NOVATypography.caption)
                .foregroundStyle(NOVAColors.primaryAccent)
            }

            if viewModel.recentPages.isEmpty {
                NOVAEmptyStateView(
                    systemImage: "square.and.pencil",
                    title: "Start Your First Note",
                    message: "Tap Quick Note above to open a structured Markdown canvas with NOVA paper templates.",
                    actionTitle: "Create Quick Note"
                ) {
                    if let page = viewModel.createQuickNote() {
                        router.navigate(to: .noteEditor(page.id))
                    }
                }
            } else {
                VStack(spacing: NOVASpacing.sm) {
                    ForEach(viewModel.recentPages, id: \.id) { page in
                        Button {
                            router.navigate(to: .noteEditor(page.id))
                        } label: {
                            NOVACard(padding: NOVASpacing.sm) {
                                HStack(alignment: .top, spacing: NOVASpacing.sm) {
                                    Image(systemName: page.isBookmarked ? "bookmark.fill" : "doc.text")
                                        .foregroundStyle(page.isBookmarked ? NOVAColors.reviewAmber : NOVAColors.primaryAccent)
                                        .padding(.top, 2)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(page.title)
                                            .novaTextStyle(NOVATypography.cardTitle)
                                            .lineLimit(1)
                                        Text(page.plainTextContent.isEmpty ? "No text yet…" : page.plainTextContent)
                                            .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                                            .lineLimit(2)
                                        HStack(spacing: NOVASpacing.xs) {
                                            Text(page.notebook?.title ?? "Notebook")
                                                .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                                            Text("·")
                                                .foregroundStyle(NOVAColors.inkTertiary)
                                            Text(page.updatedAt, style: .relative)
                                                .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(NOVAColors.inkTertiary)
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
            Text("Bookmarked Pages")
                .novaTextStyle(NOVATypography.sectionTitle)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NOVASpacing.sm) {
                    ForEach(viewModel.bookmarkedPages, id: \.id) { page in
                        Button {
                            router.navigate(to: .noteEditor(page.id))
                        } label: {
                            NOVACard(padding: NOVASpacing.sm) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Image(systemName: "bookmark.fill")
                                            .foregroundStyle(NOVAColors.reviewAmber)
                                        Text(page.title)
                                            .novaTextStyle(NOVATypography.cardTitle)
                                            .lineLimit(1)
                                    }
                                    Text(page.notebook?.title ?? "Notebook")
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
}
