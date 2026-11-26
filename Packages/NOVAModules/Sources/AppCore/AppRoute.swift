import Foundation
import Observation

/// Primary top-level workspace sections in NOVA Notes.
public enum AppSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case dashboard
    case subjects
    case notebooks
    case study
    case planner
    case aiAssistant
    case knowledgeLibrary
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .subjects: return "Subjects"
        case .notebooks: return "Notebooks"
        case .study: return "Study"
        case .planner: return "Planner"
        case .aiAssistant: return "NOVA AI"
        case .knowledgeLibrary: return "Library"
        case .settings: return "Settings"
        }
    }

    public var systemImage: String {
        switch self {
        case .dashboard: return "rectangle.grid.2x2"
        case .subjects: return "folder"
        case .notebooks: return "book.closed"
        case .study: return "rectangle.stack"
        case .planner: return "calendar.badge.clock"
        case .aiAssistant: return "sparkles"
        case .knowledgeLibrary: return "books.vertical"
        case .settings: return "gearshape"
        }
    }

    /// Compact tab bar subset used on iPhone; remaining sections live in the Library/More drawer.
    public static let compactPrimaryTabs: [AppSection] = [
        .dashboard,
        .notebooks,
        .study,
        .aiAssistant,
        .planner
    ]
}

/// Type-safe drill-down navigation routes across the connected learning workflow.
public enum AppRoute: Hashable, Sendable {
    case subjectDetail(UUID)
    case notebookDetail(UUID)
    case sectionDetail(UUID)
    case noteEditor(UUID)
    case pdfReader(UUID)
    case drawingCanvas(UUID)
    case flashcardDeck(UUID)
    case flashcardReview(UUID)
    case quizDetail(UUID)
    case quizSession(UUID)
    case aiConversation(UUID)
    case globalSearch(initialQuery: String)
}

/// Centralized navigation state shared across iPad split-view and iPhone tab navigation.
@MainActor
@Observable
public final class NavigationRouter {
    public var selectedSection: AppSection = .dashboard
    public var navigationPath: [AppRoute] = []
    public var isSearchPresented: Bool = false
    public var activeSearchQuery: String = ""

    public init(initialSection: AppSection = .dashboard) {
        self.selectedSection = initialSection
    }

    public func navigate(to route: AppRoute) {
        navigationPath.append(route)
    }

    public func switchSection(_ section: AppSection, clearStack: Bool = false) {
        selectedSection = section
        if clearStack {
            navigationPath.removeAll()
        }
    }

    public func pop() {
        guard !navigationPath.isEmpty else { return }
        navigationPath.removeLast()
    }

    public func popToRoot() {
        navigationPath.removeAll()
    }
}
