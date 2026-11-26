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

/// Adaptive root shell: NavigationSplitView on iPad/regular width, TabView on iPhone/compact width.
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
            .navigationTitle("NOVA Notes")
            .listStyle(.sidebar)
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
                            .accessibilityLabel("Global Search")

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
            tabItemView(for: .subjects)
            tabItemView(for: .notebooks)
            tabItemView(for: .study)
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
                        Button {
                            router.isSearchPresented = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .accessibilityLabel("Global Search")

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
        case .settings:
            FoundationSettingsView(persistenceController: persistenceController)
        case .study, .planner, .aiAssistant, .knowledgeLibrary:
            ScheduledPhaseNoticeView(section: section)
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
        case .noteEditor(let id):
            NoteEditorView(pageID: id, router: router, deviceID: deviceID)
        case .globalSearch(let initialQuery):
            GlobalSearchView(initialQuery: initialQuery, router: router)
        case .sectionDetail, .pdfReader, .drawingCanvas, .flashcardDeck, .flashcardReview, .quizDetail, .quizSession, .aiConversation:
            NOVAEmptyStateView(
                systemImage: "hammer",
                title: "Scheduled Module",
                message: "This workflow destination will be activated in Phases 3–5."
            )
            .novaCanvasSurface()
        }
    }

    private var storageModeLabel: String {
        switch persistenceController.activeMode {
        case .cloudKitPrivate: return "iCloud Private"
        case .localOnly: return "Local-First SQLite"
        case .inMemory: return "In-Memory"
        }
    }
}

/// Transparently indicates modules scheduled for upcoming development phases (Phases 3–7).
private struct ScheduledPhaseNoticeView: View {
    let section: AppSection

    private var scheduledPhaseLabel: String {
        switch section {
        case .study, .planner: return "Phase 4: Complete Study System"
        case .aiAssistant: return "Phase 5: AI Learning Engine"
        case .knowledgeLibrary: return "Phase 7: Knowledge Library & Analytics"
        default: return "Active"
        }
    }

    var body: some View {
        NOVAEmptyStateView(
            systemImage: section.systemImage,
            title: section.title,
            message: "Database models and navigation routes are ready. Full interactive workflows for \(section.title) will be implemented in \(scheduledPhaseLabel)."
        )
        .navigationTitle(section.title)
        .novaCanvasSurface()
    }
}
