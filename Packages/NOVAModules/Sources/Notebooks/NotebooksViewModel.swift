import Foundation
import Observation
import SwiftData
import AppCore
import DataLayer
import Persistence
import NoteEngine

public enum NotebookFilterMode: String, CaseIterable, Identifiable, Sendable {
    case all
    case favorites
    case pinned

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "All"
        case .favorites: return "Favorites"
        case .pinned: return "Pinned"
        }
    }
}

@MainActor
@Observable
public final class NotebooksViewModel {
    public var notebooks: [Notebook] = []
    public var subjects: [Subject] = []
    public var templates: [PaperTemplate] = []
    public var filterMode: NotebookFilterMode = .all
    public var selectedSubjectID: UUID? = nil
    public var searchText: String = ""
    public var errorMessage: String?

    private let notebookRepo: NotebookRepository
    private let subjectRepo: SubjectRepository
    private let templateRepo: PaperTemplateRepository

    public init(context: ModelContext, deviceID: String) {
        self.notebookRepo = NotebookRepository(context: context, deviceID: deviceID)
        self.subjectRepo = SubjectRepository(context: context, deviceID: deviceID)
        self.templateRepo = PaperTemplateRepository(context: context)
    }

    public var filteredNotebooks: [Notebook] {
        notebooks.filter { notebook in
            if let selectedSubjectID, notebook.subject?.id != selectedSubjectID && notebook.subjectID != selectedSubjectID {
                return false
            }
            switch filterMode {
            case .all: break
            case .favorites: if !notebook.isFavorite { return false }
            case .pinned: if !notebook.isPinned { return false }
            }
            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return true }
            let query = trimmed.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            let hay = "\(notebook.title) \(notebook.subtitle) \(notebook.subject?.name ?? "")"
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            return hay.contains(query)
        }
    }

    public func reload() {
        do {
            notebooks = try notebookRepo.fetchActiveNotebooks()
            subjects = try subjectRepo.fetchActiveSubjects()
            templates = try templateRepo.fetchActiveTemplates()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func createNotebook(
        title: String,
        subtitle: String,
        coverColorHex: String,
        subject: Subject?,
        defaultPaperTemplate: PaperTemplate?
    ) -> Notebook? {
        do {
            let created = try notebookRepo.createNotebook(
                title: title,
                subtitle: subtitle,
                coverColorHex: coverColorHex,
                subject: subject,
                defaultPaperTemplate: defaultPaperTemplate
            )
            reload()
            return created
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    public func toggleFavorite(_ notebook: Notebook) {
        do {
            try notebookRepo.updateNotebook(
                notebook,
                title: notebook.title,
                subtitle: notebook.subtitle,
                coverColorHex: notebook.coverColorHex,
                coverIconName: notebook.coverIconName,
                subject: notebook.subject,
                defaultPaperTemplate: notebook.defaultPaperTemplate,
                isPinned: notebook.isPinned,
                isFavorite: !notebook.isFavorite
            )
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteNotebook(_ notebook: Notebook) {
        do {
            try notebookRepo.softDelete(notebook)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
