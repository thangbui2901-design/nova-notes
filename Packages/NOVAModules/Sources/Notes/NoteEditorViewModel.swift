import Foundation
import Observation
import SwiftData
import AppCore
import DataLayer
import Persistence
import NoteEngine

@MainActor
@Observable
public final class NoteEditorViewModel {
    public private(set) var page: NotePage?
    public var title: String = ""
    public var markdownContent: String = ""
    public var selectedTemplateID: UUID?
    public var selectedSectionID: UUID?
    public var isBookmarked: Bool = false
    public var isPreviewMode: Bool = false

    public private(set) var availableTemplates: [PaperTemplate] = []
    public private(set) var availableSections: [NotebookSection] = []
    public private(set) var siblingPages: [NotePage] = []
    public private(set) var attachedTags: [Tag] = []
    public private(set) var allTags: [Tag] = []

    public private(set) var hasUnsavedChanges: Bool = false
    public private(set) var lastSavedAt: Date?
    public var errorMessage: String?

    private let pageID: UUID
    private let notebookRepo: NotebookRepository
    private let templateRepo: PaperTemplateRepository
    private var autoSaveTask: Task<Void, Never>?

    public init(pageID: UUID, context: ModelContext, deviceID: String) {
        self.pageID = pageID
        self.notebookRepo = NotebookRepository(context: context, deviceID: deviceID)
        self.templateRepo = PaperTemplateRepository(context: context)
    }

    public var wordCount: Int {
        NoteFormattingService.wordCount(of: NoteFormattingService.stripMarkdownToPlainText(markdownContent))
    }

    public var estimatedReadingMinutes: Int {
        NoteFormattingService.estimatedReadingMinutes(for: NoteFormattingService.stripMarkdownToPlainText(markdownContent))
    }

    public var selectedTemplate: PaperTemplate? {
        availableTemplates.first { $0.id == selectedTemplateID } ?? page?.paperTemplate
    }

    public var previousPageID: UUID? {
        guard let idx = siblingPages.firstIndex(where: { $0.id == pageID }), idx > 0 else { return nil }
        return siblingPages[idx - 1].id
    }

    public var nextPageID: UUID? {
        guard let idx = siblingPages.firstIndex(where: { $0.id == pageID }), idx + 1 < siblingPages.count else { return nil }
        return siblingPages[idx + 1].id
    }

    public func load() {
        do {
            availableTemplates = try templateRepo.fetchActiveTemplates()
            allTags = try notebookRepo.fetchActiveTags()
            guard let loaded = try notebookRepo.fetchPage(by: pageID) else {
                page = nil
                return
            }
            page = loaded
            title = loaded.title
            markdownContent = loaded.markdownContent
            selectedTemplateID = loaded.paperTemplate?.id ?? availableTemplates.first?.id
            selectedSectionID = loaded.section?.id
            isBookmarked = loaded.isBookmarked
            lastSavedAt = loaded.updatedAt
            attachedTags = notebookRepo.activeTags(for: loaded)
            if let notebook = loaded.notebook {
                availableSections = notebookRepo.fetchActiveSections(in: notebook)
                siblingPages = notebookRepo.fetchActivePages(in: notebook)
            }
            hasUnsavedChanges = false
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func scheduleAutoSave() {
        hasUnsavedChanges = true
        autoSaveTask?.cancel()
        autoSaveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    public func saveNow() {
        autoSaveTask?.cancel()
        guard let page else { return }
        let chosenTemplate = availableTemplates.first { $0.id == selectedTemplateID }
        let chosenSection = availableSections.first { $0.id == selectedSectionID }
        do {
            try notebookRepo.savePageContent(
                page,
                title: title,
                markdownContent: markdownContent,
                paperTemplate: chosenTemplate,
                section: chosenSection
            )
            hasUnsavedChanges = false
            lastSavedAt = page.updatedAt
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func insertSnippet(_ snippet: MarkdownSnippet) {
        markdownContent = NoteFormattingService.appendSnippet(snippet, to: markdownContent)
        scheduleAutoSave()
    }

    public func toggleBookmark() {
        guard let page else { return }
        do {
            try notebookRepo.toggleBookmark(page)
            isBookmarked = page.isBookmarked
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func addTag(named name: String) {
        guard let page else { return }
        do {
            _ = try notebookRepo.attachTag(named: name, to: page)
            attachedTags = notebookRepo.activeTags(for: page)
            allTags = try notebookRepo.fetchActiveTags()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func removeTag(_ tag: Tag) {
        guard let page else { return }
        do {
            try notebookRepo.detachTag(tag, from: page)
            attachedTags = notebookRepo.activeTags(for: page)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
