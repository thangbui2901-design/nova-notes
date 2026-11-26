import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import Persistence
import Dashboard
import Subjects
import Notebooks
import Notes
import Drawing
import PDFReader
import Flashcards
import Quiz
import StudyPlanner
import AIAssistant
import KnowledgeLibrary
import Settings

/// Adaptive root shell matching the NOVA Notes Lavender design reference on iPad & iPhone.
/// All 12 feature modules across Phases 1–8 are fully wired as one connected learning ecosystem.
struct RootNavigationView: View {
    @Bindable var persistenceController: PersistenceController
    @Bindable var router: NavigationRouter
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                iPadSplitLayout
            } else {
                iPhoneTabLayout
            }
        }
        .tint(NOVAColors.primaryAccent)
        .sheet(isPresented: $router.isSearchPresented) {
            GlobalSearchView(initialQuery: router.activeSearchQuery, router: router)
        }
    }

    private var iPadSplitLayout: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                // Branded NOVA Notes header with user's custom logo
                HStack(spacing: NOVASpacing.sm) {
                    Image("NOVALogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("NOVA Notes")
                            .font(NOVATypography.cardTitle)
                            .foregroundStyle(NOVAColors.inkPrimary)
                        Text("Personal AI Learning")
                            .font(NOVATypography.micro)
                            .foregroundStyle(NOVAColors.inkSecondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, NOVASpacing.md)
                .padding(.vertical, NOVASpacing.sm)

                List(AppSection.allCases, selection: Binding(
                    get: { router.selectedSection },
                    set: { newValue in
                        if let newValue {
                            router.switchSection(newValue, clearStack: true)
                        }
                    }
                )) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .tag(section)
                }
                .listStyle(.sidebar)

                // iCloud Sync footer pill inspired by design reference
                HStack(spacing: NOVASpacing.xs) {
                    Image(systemName: persistenceController.syncStatusStore.snapshot.state.systemImage)
                        .foregroundStyle(NOVAColors.primaryAccent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Đồng bộ iCloud")
                            .font(NOVATypography.caption)
                            .foregroundStyle(NOVAColors.inkPrimary)
                        Text(persistenceController.syncStatusStore.snapshot.state.displayTitle)
                            .font(NOVATypography.micro)
                            .foregroundStyle(NOVAColors.inkSecondary)
                    }
                    Spacer()
                }
                .padding(NOVASpacing.sm)
                .background(
                    RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                        .fill(NOVAColors.elevatedSurface)
                )
                .padding(NOVASpacing.sm)
            }
            .background(NOVAColors.sidebarSurface)
            .navigationTitle("NOVA Notes")
            .navigationBarTitleDisplayMode(.inline)
        } detail: {
            NavigationStack(path: $router.navigationPath) {
                sectionContent(for: router.selectedSection)
                    .navigationDestination(for: AppRoute.self) { route in
                        routeDestination(for: route)
                    }
                    .toolbar {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            Button {
                                router.isSearchPresented = true
                            } label: {
                                Image(systemName: "magnifyingglass")
                            }
                            .accessibilityLabel("Tìm kiếm toàn cục")

                            SyncStatusIndicator(snapshot: persistenceController.syncStatusStore.snapshot)
                        }
                    }
            }
        }
    }

    private var iPhoneTabLayout: some View {
        TabView(selection: Binding(
            get: { router.selectedSection },
            set: { router.switchSection($0, clearStack: true) }
        )) {
            tabItemView(for: .dashboard)
            tabItemView(for: .notebooks)
            tabItemView(for: .study)
            tabItemView(for: .aiAssistant)
            tabItemView(for: .settings)
        }
    }

    private func tabItemView(for section: AppSection) -> some View {
        NavigationStack(path: Binding(
            get: { router.selectedSection == section ? router.navigationPath : [] },
            set: { newPath in
                if router.selectedSection == section {
                    router.navigationPath = newPath
                }
            }
        )) {
            sectionContent(for: section)
                .navigationDestination(for: AppRoute.self) { route in
                    routeDestination(for: route)
                }
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Menu {
                            Button("Thư mục môn học", systemImage: "folder") {
                                router.switchSection(.subjects, clearStack: true)
                            }
                            Button("Tài liệu PDF", systemImage: "doc.richtext") {
                                router.switchSection(.pdfs, clearStack: true)
                            }
                            Button("Kế hoạch & Pomodoro", systemImage: "calendar.badge.clock") {
                                router.switchSection(.planner, clearStack: true)
                            }
                            Button("Thư viện & Thống kê", systemImage: "books.vertical") {
                                router.switchSection(.knowledgeLibrary, clearStack: true)
                            }
                        } label: {
                            Image(systemName: "square.grid.2x2")
                        }

                        Button {
                            router.isSearchPresented = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }

                        SyncStatusIndicator(snapshot: persistenceController.syncStatusStore.snapshot)
                    }
                }
        }
        .tabItem {
            Label(section.title, systemImage: section.systemImage)
        }
        .tag(section)
    }

    @ViewBuilder
    private func sectionContent(for section: AppSection) -> some View {
        let deviceID = persistenceController.environment.deviceID
        switch section {
        case .dashboard:
            DashboardView(
                router: router,
                deviceID: deviceID,
                storageModeDescription: storageModeLabel
            )
        case .subjects:
            SubjectsListView(router: router, deviceID: deviceID)
        case .notebooks:
            NotebooksListView(router: router, deviceID: deviceID)
        case .pdfs:
            PDFLibraryView(router: router, deviceID: deviceID)
        case .study:
            StudySystemHubView(router: router, deviceID: deviceID)
        case .planner:
            StudyPlannerView(deviceID: deviceID)
        case .aiAssistant:
            AIAssistantView(router: router, deviceID: deviceID)
        case .knowledgeLibrary:
            KnowledgeLibraryView(router: router, deviceID: deviceID)
        case .settings:
            SettingsView(persistenceController: persistenceController)
        }
    }

    @ViewBuilder
    private func routeDestination(for route: AppRoute) -> some View {
        let deviceID = persistenceController.environment.deviceID
        switch route {
        case .subjectDetail(let id):
            SubjectDetailView(subjectID: id, router: router, deviceID: deviceID)
        case .notebookDetail(let id):
            NotebookDetailView(notebookID: id, router: router, deviceID: deviceID)
        case .sectionDetail(let id):
            NotebookDetailView(notebookID: id, router: router, deviceID: deviceID)
        case .noteEditor(let id):
            NoteEditorView(pageID: id, router: router, deviceID: deviceID)
        case .drawingCanvas(let pageID):
            DrawingCanvasView(pageID: pageID, deviceID: deviceID)
        case .pdfReader(let pdfID):
            PDFReaderView(pdfID: pdfID, router: router, deviceID: deviceID)
        case .flashcardDeck(let deckID):
            FlashcardDeckDetailView(deckID: deckID, router: router, deviceID: deviceID)
        case .flashcardReview(let deckID):
            FlashcardReviewSessionView(deckID: deckID, deviceID: deviceID)
        case .quizDetail(let quizID), .quizSession(let quizID):
            QuizDetailAndPlayerView(quizID: quizID, deviceID: deviceID)
        case .aiConversation:
            AIAssistantView(router: router, deviceID: deviceID)
        case .aiContextAction(_, _, let promptHint):
            AIAssistantView(router: router, deviceID: deviceID, initialPromptHint: promptHint)
        case .globalSearch(let initialQuery):
            GlobalSearchView(initialQuery: initialQuery, router: router)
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

/// Combined Study System Hub uniting SM-2 Flashcards, 4-format Quizzes, and Study Planner.
private struct StudySystemHubView: View {
    let router: NavigationRouter
    let deviceID: String
    @State private var mode: StudyTabMode = .flashcards

    enum StudyTabMode: String, CaseIterable, Identifiable {
        case flashcards = "Flashcards (SM-2)"
        case quizzes = "Kiểm tra (Quiz)"
        case planner = "Pomodoro & Kế hoạch"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Hệ thống ôn tập", selection: $mode) {
                ForEach(StudyTabMode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .padding(NOVASpacing.md)
            .background(NOVAColors.elevatedSurface)

            Divider()

            switch mode {
            case .flashcards:
                FlashcardsHomeView(router: router, deviceID: deviceID)
            case .quizzes:
                QuizListView(router: router, deviceID: deviceID)
            case .planner:
                StudyPlannerView(deviceID: deviceID)
            }
        }
        .navigationTitle("Hệ thống Ôn tập")
        .novaCanvasSurface()
    }
}
