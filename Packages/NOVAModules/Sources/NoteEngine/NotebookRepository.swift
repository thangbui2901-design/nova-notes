import Foundation
import SwiftData
import AppCore
import DataLayer
import Persistence

/// Repository managing Notebooks, Sections, NotePages, and Tags with CloudKit-safe soft deletion.
@MainActor
public final class NotebookRepository {
    private let context: ModelContext
    private let deviceID: String

    public init(context: ModelContext, deviceID: String) {
        self.context = context
        self.deviceID = deviceID
    }

    // MARK: - Notebooks

    public func fetchActiveNotebooks(forSubjectID subjectID: UUID? = nil) throws -> [Notebook] {
        let descriptor = FetchDescriptor<Notebook>(
            predicate: #Predicate<Notebook> { $0.isSoftDeleted == false },
            sortBy: [
                SortDescriptor(\Notebook.updatedAt, order: .reverse)
            ]
        )
        let all = try context.fetch(descriptor).sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.updatedAt > rhs.updatedAt
        }
        if let subjectID {
            return all.filter { $0.subject?.id == subjectID || $0.subjectID == subjectID }
        }
        return all
    }

    public func fetchNotebook(by id: UUID) throws -> Notebook? {
        let targetID = id
        let descriptor = FetchDescriptor<Notebook>(
            predicate: #Predicate<Notebook> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).first
    }

    @discardableResult
    public func createNotebook(
        title: String,
        subtitle: String = "",
        coverColorHex: String = "#2563EB",
        coverIconName: String = "text.book.closed",
        subject: Subject? = nil,
        defaultPaperTemplate: PaperTemplate? = nil
    ) throws -> Notebook {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Notebook Title", message: "Notebook title cannot be empty.")
        }

        let resolvedTemplate: PaperTemplate?
        if let defaultPaperTemplate {
            resolvedTemplate = defaultPaperTemplate
        } else {
            let templateRepo = PaperTemplateRepository(context: context)
            resolvedTemplate = try templateRepo.fetchActiveTemplates().first
        }

        let notebook = Notebook(
            title: trimmed,
            subtitle: subtitle.trimmingCharacters(in: .whitespacesAndNewlines),
            coverColorHex: coverColorHex,
            coverIconName: coverIconName,
            deviceID: deviceID
        )
        context.insert(notebook)
        notebook.subject = subject
        notebook.subjectID = subject?.id
        notebook.defaultPaperTemplate = resolvedTemplate
        notebook.defaultPaperTemplateID = resolvedTemplate?.id
        try context.save()
        return notebook
    }

    public func updateNotebook(
        _ notebook: Notebook,
        title: String,
        subtitle: String,
        coverColorHex: String,
        coverIconName: String,
        subject: Subject?,
        defaultPaperTemplate: PaperTemplate?,
        isPinned: Bool,
        isFavorite: Bool
    ) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Notebook Title", message: "Notebook title cannot be empty.")
        }
        notebook.title = trimmed
        notebook.subtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        notebook.coverColorHex = HexColorValidator.normalizedHex(coverColorHex)
        notebook.coverIconName = coverIconName
        notebook.subject = subject
        notebook.subjectID = subject?.id
        notebook.defaultPaperTemplate = defaultPaperTemplate
        notebook.defaultPaperTemplateID = defaultPaperTemplate?.id
        notebook.isPinned = isPinned
        notebook.isFavorite = isFavorite
        notebook.touch(deviceID: deviceID)
        try context.save()
    }

    public func softDelete(_ notebook: Notebook) throws {
        try SoftDeleteService.softDelete(notebook: notebook, cascadeToChildren: true, deviceID: deviceID, in: context)
    }

    // MARK: - Sections

    public func fetchActiveSections(in notebook: Notebook) -> [NotebookSection] {
        (notebook.sections ?? [])
            .filter { !$0.isSoftDeleted }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    @discardableResult
    public func createSection(
        title: String,
        colorHex: String = "#475569",
        in notebook: Notebook
    ) throws -> NotebookSection {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Section Title", message: "Section title cannot be empty.")
        }
        let nextOrder = fetchActiveSections(in: notebook).count
        let section = NotebookSection(
            title: trimmed,
            colorHex: colorHex,
            sortOrder: nextOrder,
            deviceID: deviceID
        )
        context.insert(section)
        section.notebook = notebook
        section.notebookID = notebook.id
        notebook.touch(deviceID: deviceID)
        try context.save()
        return section
    }

    public func renameSection(_ section: NotebookSection, title: String) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Section Title", message: "Section title cannot be empty.")
        }
        section.title = trimmed
        section.touch(deviceID: deviceID)
        try context.save()
    }

    public func softDelete(_ section: NotebookSection) throws {
        section.markSoftDeleted(deviceID: deviceID)
        for page in section.notePages ?? [] where !page.isSoftDeleted {
            page.section = nil
            page.sectionID = nil
            page.touch(deviceID: deviceID)
        }
        try context.save()
    }

    // MARK: - NotePages

    public func fetchActivePages(in notebook: Notebook, sectionID: UUID? = nil) -> [NotePage] {
        let active = (notebook.notePages ?? []).filter { !$0.isSoftDeleted }
        let filtered: [NotePage]
        if let sectionID {
            filtered = active.filter { $0.section?.id == sectionID || $0.sectionID == sectionID }
        } else {
            filtered = active
        }
        return filtered.sorted { lhs, rhs in
            if lhs.pageIndex != rhs.pageIndex {
                return lhs.pageIndex < rhs.pageIndex
            }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    public func fetchRecentPages(limit: Int = 10) throws -> [NotePage] {
        var descriptor = FetchDescriptor<NotePage>(
            predicate: #Predicate<NotePage> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\NotePage.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor)
    }

    public func fetchBookmarkedPages() throws -> [NotePage] {
        let descriptor = FetchDescriptor<NotePage>(
            predicate: #Predicate<NotePage> { $0.isSoftDeleted == false && $0.isBookmarked == true },
            sortBy: [SortDescriptor(\NotePage.updatedAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    public func fetchPage(by id: UUID) throws -> NotePage? {
        let targetID = id
        let descriptor = FetchDescriptor<NotePage>(
            predicate: #Predicate<NotePage> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).first
    }

    @discardableResult
    public func createPage(
        title: String = "",
        initialMarkdown: String = "",
        in notebook: Notebook,
        section: NotebookSection? = nil,
        paperTemplate: PaperTemplate? = nil
    ) throws -> NotePage {
        let existingPages = fetchActivePages(in: notebook)
        let nextIndex = (existingPages.map(\.pageIndex).max() ?? -1) + 1
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = trimmedTitle.isEmpty ? "Page \(nextIndex + 1)" : trimmedTitle
        let plainText = NoteFormattingService.stripMarkdownToPlainText(initialMarkdown)

        let resolvedTemplate = paperTemplate ?? notebook.defaultPaperTemplate
        let page = NotePage(
            title: resolvedTitle,
            pageIndex: nextIndex,
            plainTextContent: plainText,
            markdownContent: initialMarkdown,
            deviceID: deviceID
        )
        context.insert(page)
        page.notebook = notebook
        page.notebookID = notebook.id
        page.section = section
        page.sectionID = section?.id
        page.paperTemplate = resolvedTemplate
        page.paperTemplateID = resolvedTemplate?.id
        notebook.touch(deviceID: deviceID)
        try context.save()
        return page
    }

    public func savePageContent(
        _ page: NotePage,
        title: String,
        markdownContent: String,
        paperTemplate: PaperTemplate?,
        section: NotebookSection?
    ) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        page.title = trimmed.isEmpty ? "Page \(page.pageIndex + 1)" : trimmed
        page.markdownContent = markdownContent
        page.plainTextContent = NoteFormattingService.stripMarkdownToPlainText(markdownContent)
        page.paperTemplate = paperTemplate
        page.paperTemplateID = paperTemplate?.id
        page.section = section
        page.sectionID = section?.id
        page.touch(deviceID: deviceID)
        page.notebook?.touch(deviceID: deviceID)
        try context.save()
    }

    public func toggleBookmark(_ page: NotePage) throws {
        page.isBookmarked.toggle()
        page.touch(deviceID: deviceID)
        try context.save()
    }

    public func softDelete(_ page: NotePage) throws {
        page.markSoftDeleted(deviceID: deviceID)
        for link in page.noteTags ?? [] where !link.isSoftDeleted {
            link.markSoftDeleted(deviceID: deviceID)
        }
        try context.save()
    }

    // MARK: - Tags & NoteTags

    public func fetchActiveTags() throws -> [Tag] {
        let descriptor = FetchDescriptor<Tag>(
            predicate: #Predicate<Tag> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\Tag.name, order: .forward)]
        )
        return try context.fetch(descriptor)
    }

    public func activeTags(for page: NotePage) -> [Tag] {
        (page.noteTags ?? [])
            .filter { !$0.isSoftDeleted }
            .compactMap(\.tag)
            .filter { !$0.isSoftDeleted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    @discardableResult
    public func attachTag(named rawName: String, colorHex: String = "#0D9488", to page: NotePage) throws -> Tag {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NOVAError.validationFailed(field: "Tag", message: "Tag name cannot be empty.")
        }
        let normalized = trimmed.lowercased()

        let allTags = try fetchActiveTags()
        let tag: Tag
        if let existing = allTags.first(where: { $0.normalizedName == normalized }) {
            tag = existing
        } else {
            tag = Tag(name: trimmed, colorHex: colorHex, deviceID: deviceID)
            context.insert(tag)
        }

        let alreadyLinked = (page.noteTags ?? []).contains { link in
            !link.isSoftDeleted && (link.tag?.id == tag.id || link.tagID == tag.id)
        }
        if !alreadyLinked {
            let join = NoteTag(deviceID: deviceID)
            context.insert(join)
            join.notePage = page
            join.notePageID = page.id
            join.tag = tag
            join.tagID = tag.id
            page.touch(deviceID: deviceID)
        }
        try context.save()
        return tag
    }

    public func detachTag(_ tag: Tag, from page: NotePage) throws {
        for link in page.noteTags ?? [] where !link.isSoftDeleted {
            if link.tag?.id == tag.id || link.tagID == tag.id {
                link.markSoftDeleted(deviceID: deviceID)
            }
        }
        page.touch(deviceID: deviceID)
        try context.save()
    }
}
