import Foundation
import AppCore

public enum SearchCategory: String, CaseIterable, Identifiable, Sendable {
    case all
    case subjects
    case notebooks
    case notes
    case tags
    case pdfs

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All"
        case .subjects: return "Subjects"
        case .notebooks: return "Notebooks"
        case .notes: return "Notes"
        case .tags: return "Tags"
        case .pdfs: return "PDFs"
        }
    }

    public var systemImage: String {
        switch self {
        case .all: return "magnifyingglass"
        case .subjects: return "folder"
        case .notebooks: return "book.closed"
        case .notes: return "doc.text"
        case .tags: return "tag"
        case .pdfs: return "doc.richtext"
        }
    }
}

public struct SearchResultItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let entityID: UUID
    public let category: SearchCategory
    public let title: String
    public let subtitle: String
    public let matchedSnippet: String
    public let updatedAt: Date
    public let relevanceScore: Int
    public let destinationRoute: AppRoute?

    public init(
        id: UUID = UUID(),
        entityID: UUID,
        category: SearchCategory,
        title: String,
        subtitle: String,
        matchedSnippet: String,
        updatedAt: Date,
        relevanceScore: Int,
        destinationRoute: AppRoute?
    ) {
        self.id = id
        self.entityID = entityID
        self.category = category
        self.title = title
        self.subtitle = subtitle
        self.matchedSnippet = matchedSnippet
        self.updatedAt = updatedAt
        self.relevanceScore = relevanceScore
        self.destinationRoute = destinationRoute
    }
}
