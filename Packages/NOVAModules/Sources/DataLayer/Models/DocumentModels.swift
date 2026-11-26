import Foundation
import SwiftData
import AppCore

/// PencilKit drawing metadata linked to an external binary asset for CloudKit CKAsset sync.
@Model
public final class DrawingDocument: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var canvasWidth: Double = 768
    public var canvasHeight: Double = 1024
    public var strokeCount: Int = 0
    public var ocrExtractedText: String = ""
    public var drawingRelativePath: String? = nil
    public var checksumSHA256: String? = nil

    public var notePageID: UUID? = nil
    public var mediaAssetID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var notePage: NotePage? = nil
    public var mediaAsset: MediaAsset? = nil

    public init(
        id: UUID = UUID(),
        title: String = "Handwriting Layer",
        canvasWidth: Double = 768,
        canvasHeight: Double = 1024,
        notePage: NotePage? = nil,
        mediaAsset: MediaAsset? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.notePage = notePage
        self.notePageID = notePage?.id
        self.mediaAsset = mediaAsset
        self.mediaAssetID = mediaAsset?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Imported textbook or study PDF metadata; binary file is managed by AssetSyncService via CKAsset.
@Model
public final class PDFDocument: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var author: String = ""
    public var originalFileName: String = ""
    public var pageCount: Int = 0
    public var lastReadPageIndex: Int = 0
    public var indexedTextSummary: String = ""
    public var isTextIndexed: Bool = false
    public var fileSizeBytes: Int64 = 0
    public var checksumSHA256: String? = nil
    public var localRelativePath: String? = nil

    public var subjectID: UUID? = nil
    public var notebookID: UUID? = nil
    public var mediaAssetID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil
    public var notebook: Notebook? = nil
    public var mediaAsset: MediaAsset? = nil

    @Relationship(deleteRule: .nullify, inverse: \PDFAnnotation.pdfDocument)
    public var annotations: [PDFAnnotation]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        originalFileName: String = "",
        pageCount: Int = 0,
        subject: Subject? = nil,
        notebook: Notebook? = nil,
        mediaAsset: MediaAsset? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.originalFileName = originalFileName
        self.pageCount = pageCount
        self.subject = subject
        self.subjectID = subject?.id
        self.notebook = notebook
        self.notebookID = notebook?.id
        self.mediaAsset = mediaAsset
        self.mediaAssetID = mediaAsset?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Persistent annotation attached to a specific page and bounding box in a PDFDocument.
@Model
public final class PDFAnnotation: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var pageIndex: Int = 0
    public var kindRaw: String = PDFAnnotationKind.highlight.rawValue
    public var colorHex: String = "#FBBF24"
    public var quotedText: String = ""
    public var noteText: String = ""
    public var boundsX: Double = 0
    public var boundsY: Double = 0
    public var boundsWidth: Double = 0
    public var boundsHeight: Double = 0
    public var inkAssetRelativePath: String? = nil

    public var pdfDocumentID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var pdfDocument: PDFDocument? = nil

    public var kind: PDFAnnotationKind {
        get { PDFAnnotationKind(rawValue: kindRaw) ?? .highlight }
        set { kindRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        kind: PDFAnnotationKind = .highlight,
        colorHex: String = "#FBBF24",
        quotedText: String = "",
        noteText: String = "",
        pdfDocument: PDFDocument? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.kindRaw = kind.rawValue
        self.colorHex = HexColorValidator.normalizedHex(colorHex)
        self.quotedText = quotedText
        self.noteText = noteText
        self.pdfDocument = pdfDocument
        self.pdfDocumentID = pdfDocument?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Large binary asset descriptor synchronized via CloudKit CKAsset (never stored inline in SQLite).
@Model
public final class MediaAsset: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var kindRaw: String = MediaAssetKind.attachment.rawValue
    public var fileName: String = ""
    public var mimeType: String = "application/octet-stream"
    public var localRelativePath: String = ""
    public var fileSizeBytes: Int64 = 0
    public var checksumSHA256: String = ""
    public var cloudRecordName: String? = nil
    public var uploadStateRaw: String = AssetSyncUploadState.localOnly.rawValue
    public var retryCount: Int = 0
    public var lastSyncError: String? = nil

    public var notePageID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var notePage: NotePage? = nil

    @Relationship(deleteRule: .nullify, inverse: \PDFDocument.mediaAsset)
    public var pdfDocuments: [PDFDocument]? = []

    @Relationship(deleteRule: .nullify, inverse: \DrawingDocument.mediaAsset)
    public var drawingDocuments: [DrawingDocument]? = []

    public var kind: MediaAssetKind {
        get { MediaAssetKind(rawValue: kindRaw) ?? .attachment }
        set { kindRaw = newValue.rawValue }
    }

    public var uploadState: AssetSyncUploadState {
        get { AssetSyncUploadState(rawValue: uploadStateRaw) ?? .localOnly }
        set { uploadStateRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        kind: MediaAssetKind,
        fileName: String,
        mimeType: String,
        localRelativePath: String,
        fileSizeBytes: Int64 = 0,
        checksumSHA256: String = "",
        notePage: NotePage? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.fileName = fileName
        self.mimeType = mimeType
        self.localRelativePath = localRelativePath
        self.fileSizeBytes = fileSizeBytes
        self.checksumSHA256 = checksumSHA256
        self.notePage = notePage
        self.notePageID = notePage?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Reusable paper ruling & tone template for notebooks and note pages.
@Model
public final class PaperTemplate: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var name: String = ""
    public var styleRaw: String = PaperStyleType.ruled.rawValue
    public var paperToneRaw: String = "ivory"
    public var lineSpacingPoints: Double = 28.0
    public var isBuiltIn: Bool = false
    public var sortOrder: Int = 0

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \Notebook.defaultPaperTemplate)
    public var notebooks: [Notebook]? = []

    @Relationship(deleteRule: .nullify, inverse: \NotePage.paperTemplate)
    public var notePages: [NotePage]? = []

    public var style: PaperStyleType {
        get { PaperStyleType(rawValue: styleRaw) ?? .ruled }
        set { styleRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        name: String,
        style: PaperStyleType = .ruled,
        paperToneRaw: String = "ivory",
        lineSpacingPoints: Double = 28.0,
        isBuiltIn: Bool = false,
        sortOrder: Int = 0,
        deviceID: String = ""
    ) {
        self.id = id
        self.name = name
        self.styleRaw = style.rawValue
        self.paperToneRaw = paperToneRaw
        self.lineSpacingPoints = lineSpacingPoints
        self.isBuiltIn = isBuiltIn
        self.sortOrder = sortOrder
        self.lastModifiedDeviceID = deviceID
    }
}

/// Disambiguation aliases for modules that also import PDFKit.
public typealias NOVAPDFDocument = PDFDocument
public typealias NOVAPDFAnnotation = PDFAnnotation
