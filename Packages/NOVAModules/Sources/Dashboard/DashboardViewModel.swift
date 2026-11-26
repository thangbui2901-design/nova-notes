import Foundation
import Observation
import SwiftData
import AppCore
import DataLayer
import Persistence
import NoteEngine

@MainActor
@Observable
public final class DashboardViewModel {
    public private(set) var subjects: [Subject] = []
    public private(set) var notebooks: [Notebook] = []
    public private(set) var recentPages: [NotePage] = []
    public private(set) var bookmarkedPages: [NotePage] = []
    public private(set) var totalTagCount: Int = 0
    public private(set) var totalTemplateCount: Int = 0
    public var errorMessage: String?

    private let subjectRepo: SubjectRepository
    private let notebookRepo: NotebookRepository
    private let templateRepo: PaperTemplateRepository

    public init(context: ModelContext, deviceID: String) {
        self.subjectRepo = SubjectRepository(context: context, deviceID: deviceID)
        self.notebookRepo = NotebookRepository(context: context, deviceID: deviceID)
        self.templateRepo = PaperTemplateRepository(context: context)
    }

    public var pinnedSubjects: [Subject] {
        subjects.filter(\.isPinned)
    }

    public var totalNotePageCount: Int {
        notebooks.reduce(0) { sum, notebook in
            sum + (notebook.notePages ?? []).filter { !$0.isSoftDeleted }.count
        }
    }

    public var greetingTitle: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good Morning"
        case 12..<18: return "Good Afternoon"
        default: return "Good Evening"
        }
    }

    public func reload() {
        do {
            subjects = try subjectRepo.fetchActiveSubjects()
            notebooks = try notebookRepo.fetchActiveNotebooks()
            recentPages = try notebookRepo.fetchRecentPages(limit: 8)
            bookmarkedPages = try notebookRepo.fetchBookmarkedPages()
            totalTagCount = try notebookRepo.fetchActiveTags().count
            totalTemplateCount = try templateRepo.fetchActiveTemplates().count
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Creates a quick note inside the most recently updated notebook,
    /// or creates a personal Inbox notebook automatically on first use.
    public func createQuickNote() -> NotePage? {
        do {
            let targetNotebook: Notebook
            if let recent = notebooks.first {
                targetNotebook = recent
            } else {
                let inboxSubject: Subject
                if let existing = subjects.first {
                    inboxSubject = existing
                } else {
                    inboxSubject = try subjectRepo.createSubject(
                        name: "General Studies",
                        detail: "Personal quick notes & scratchpad",
                        colorHex: "#2563EB",
                        iconName: "book.closed"
                    )
                }
                targetNotebook = try notebookRepo.createNotebook(
                    title: "Quick Notes",
                    subtitle: "Capture ideas immediately",
                    coverColorHex: inboxSubject.colorHex,
                    subject: inboxSubject
                )
            }

            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
            let page = try notebookRepo.createPage(
                title: "Quick Note · \(formatter.string(from: Date()))",
                in: targetNotebook
            )
            reload()
            return page
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
