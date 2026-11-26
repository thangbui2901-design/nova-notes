import Foundation
import Observation

/// Primary top-level workspace sections in NOVA Notes (Vietnamese-friendly academic workspace).
public enum AppSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case dashboard
    case subjects
    case notebooks
    case pdfs
    case study
    case planner
    case aiAssistant
    case knowledgeLibrary
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dashboard: return "Trang chủ"
        case .subjects: return "Thư mục"
        case .notebooks: return "Sổ tay"
        case .pdfs: return "Tài liệu PDF"
        case .study: return "Ôn tập"
        case .planner: return "Kế hoạch"
        case .aiAssistant: return "NOVA AI"
        case .knowledgeLibrary: return "Thư viện"
        case .settings: return "Cài đặt"
        }
    }

    public var systemImage: String {
        switch self {
        case .dashboard: return "house.fill"
        case .subjects: return "folder.fill"
        case .notebooks: return "book.closed.fill"
        case .pdfs: return "doc.richtext.fill"
        case .study: return "rectangle.stack.fill"
        case .planner: return "calendar.badge.clock"
        case .aiAssistant: return "sparkles"
        case .knowledgeLibrary: return "books.vertical.fill"
        case .settings: return "gearshape.fill"
        }
    }

    /// Compact 5-tab bar used on iPhone.
    public static let compactPrimaryTabs: [AppSection] = [
        .dashboard,
        .notebooks,
        .study,
        .aiAssistant,
        .knowledgeLibrary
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
    case aiContextAction(entityType: String, entityID: UUID, promptHint: String)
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
