import Foundation
import SwiftData
import AppCore

/// Top-level academic or personal learning subject (e.g., Linear Algebra, Organic Chemistry).
@Model
public final class Subject: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var name: String = ""
    public var detail: String = ""
    public var colorHex: String = "#2563EB"
    public var iconName: String = "book.closed"
    public var sortOrder: Int = 0
    public var isPinned: Bool = false
    public var isArchived: Bool = false

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \Notebook.subject)
    public var notebooks: [Notebook]? = []

    @Relationship(deleteRule: .nullify, inverse: \PDFDocument.subject)
    public var pdfDocuments: [PDFDocument]? = []

    @Relationship(deleteRule: .nullify, inverse: \FlashcardDeck.subject)
    public var flashcardDecks: [FlashcardDeck]? = []

    @Relationship(deleteRule: .nullify, inverse: \Quiz.subject)
    public var quizzes: [Quiz]? = []

    @Relationship(deleteRule: .nullify, inverse: \StudyTask.subject)
    public var studyTasks: [StudyTask]? = []

    @Relationship(deleteRule: .nullify, inverse: \StudyGoal.subject)
    public var studyGoals: [StudyGoal]? = []

    @Relationship(deleteRule: .nullify, inverse: \StudySession.subject)
    public var studySessions: [StudySession]? = []

    public init(
        id: UUID = UUID(),
        name: String,
        detail: String = "",
        colorHex: String = "#2563EB",
        iconName: String = "book.closed",
        sortOrder: Int = 0,
        isPinned: Bool = false,
        deviceID: String = ""
    ) {
        self.id = id
        self.name = name
        self.detail = detail
        self.colorHex = HexColorValidator.normalizedHex(colorHex)
        self.iconName = iconName
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.lastModifiedDeviceID = deviceID
    }
}

/// Organized notebook inside a subject, holding sections, typed/handwritten pages, and attached PDFs.
@Model
public final class Notebook: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var subtitle: String = ""
    public var coverColorHex: String = "#2563EB"
    public var coverIconName: String = "text.book.closed"
    public var sortOrder: Int = 0
    public var isPinned: Bool = false
    public var isFavorite: Bool = false

    // Out-of-order CloudKit reconciliation hints
    public var subjectID: UUID? = nil
    public var defaultPaperTemplateID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil
    public var defaultPaperTemplate: PaperTemplate? = nil

    @Relationship(deleteRule: .nullify, inverse: \Section.notebook)
    public var sections: [Section]? = []

    @Relationship(deleteRule: .nullify, inverse: \NotePage.notebook)
    public var notePages: [NotePage]? = []

    @Relationship(deleteRule: .nullify, inverse: \PDFDocument.notebook)
    public var pdfDocuments: [PDFDocument]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        subtitle: String = "",
        coverColorHex: String = "#2563EB",
        coverIconName: String = "text.book.closed",
        subject: Subject? = nil,
        defaultPaperTemplate: PaperTemplate? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.coverColorHex = HexColorValidator.normalizedHex(coverColorHex)
        self.coverIconName = coverIconName
        self.subject = subject
        self.subjectID = subject?.id
        self.defaultPaperTemplate = defaultPaperTemplate
        self.defaultPaperTemplateID = defaultPaperTemplate?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Chapter or topic divider inside a Notebook.
@Model
public final class Section: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var colorHex: String = "#475569"
    public var sortOrder: Int = 0

    public var notebookID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var notebook: Notebook? = nil

    @Relationship(deleteRule: .nullify, inverse: \NotePage.section)
    public var notePages: [NotePage]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        colorHex: String = "#475569",
        sortOrder: Int = 0,
        notebook: Notebook? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.colorHex = HexColorValidator.normalizedHex(colorHex)
        self.sortOrder = sortOrder
        self.notebook = notebook
        self.notebookID = notebook?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Individual note page supporting both rich typed text and Apple Pencil handwriting layers.
@Model
public final class NotePage: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var pageIndex: Int = 0
    public var plainTextContent: String = ""
    public var markdownContent: String = ""
    public var recognizedHandwritingText: String = ""
    public var orientationRaw: String = PageOrientationType.portrait.rawValue
    public var isBookmarked: Bool = false
    public var isAIGenerated: Bool = false

    // Out-of-order CloudKit reconciliation hints
    public var notebookID: UUID? = nil
    public var sectionID: UUID? = nil
    public var paperTemplateID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var notebook: Notebook? = nil
    public var section: Section? = nil
    public var paperTemplate: PaperTemplate? = nil

    @Relationship(deleteRule: .nullify, inverse: \NoteTag.notePage)
    public var noteTags: [NoteTag]? = []

    @Relationship(deleteRule: .nullify, inverse: \DrawingDocument.notePage)
    public var drawingDocuments: [DrawingDocument]? = []

    @Relationship(deleteRule: .nullify, inverse: \MediaAsset.notePage)
    public var mediaAssets: [MediaAsset]? = []

    public var orientation: PageOrientationType {
        get { PageOrientationType(rawValue: orientationRaw) ?? .portrait }
        set { orientationRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        title: String = "Untitled Page",
        pageIndex: Int = 0,
        plainTextContent: String = "",
        markdownContent: String = "",
        notebook: Notebook? = nil,
        section: Section? = nil,
        paperTemplate: PaperTemplate? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.pageIndex = pageIndex
        self.plainTextContent = plainTextContent
        self.markdownContent = markdownContent
        self.notebook = notebook
        self.notebookID = notebook?.id
        self.section = section
        self.sectionID = section?.id
        self.paperTemplate = paperTemplate
        self.paperTemplateID = paperTemplate?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Reusable personal tag for cross-subject knowledge indexing.
@Model
public final class Tag: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var name: String = ""
    public var normalizedName: String = ""
    public var colorHex: String = "#0D9488"

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \NoteTag.tag)
    public var noteTags: [NoteTag]? = []

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#0D9488",
        deviceID: String = ""
    ) {
        self.id = id
        self.name = name
        self.normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.colorHex = HexColorValidator.normalizedHex(colorHex)
        self.lastModifiedDeviceID = deviceID
    }
}

/// CloudKit-safe explicit join entity linking NotePage and Tag.
@Model
public final class NoteTag: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var notePageID: UUID? = nil
    public var tagID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var notePage: NotePage? = nil
    public var tag: Tag? = nil

    public init(
        id: UUID = UUID(),
        notePage: NotePage? = nil,
        tag: Tag? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.notePage = notePage
        self.notePageID = notePage?.id
        self.tag = tag
        self.tagID = tag?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Disambiguation alias for SwiftUI views where SwiftUI.Section is also in scope.
public typealias NotebookSection = Section
