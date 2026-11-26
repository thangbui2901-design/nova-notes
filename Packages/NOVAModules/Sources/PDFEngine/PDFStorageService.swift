import Foundation
import SwiftData
import AppCore
import DataLayer
import AssetManagement
#if canImport(PDFKit)
import PDFKit
#endif

/// Manages PDF imports, text extraction for search/AI indexing, and persistent PDF annotations.
@MainActor
public final class PDFStorageService {
    private let context: ModelContext
    private let storage: AssetStorageService
    private let deviceID: String

    public init(context: ModelContext, storage: AssetStorageService = AssetStorageService(), deviceID: String) {
        self.context = context
        self.storage = storage
        self.deviceID = deviceID
    }

    public func fetchActivePDFs(forSubjectID subjectID: UUID? = nil) throws -> [DataLayer.PDFDocument] {
        let descriptor = FetchDescriptor<DataLayer.PDFDocument>(
            predicate: #Predicate<DataLayer.PDFDocument> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\DataLayer.PDFDocument.updatedAt, order: .reverse)]
        )
        let all = try context.fetch(descriptor)
        if let subjectID {
            return all.filter { $0.subject?.id == subjectID || $0.subjectID == subjectID }
        }
        return all
    }

    public func fetchPDF(by id: UUID) throws -> DataLayer.PDFDocument? {
        let targetID = id
        let descriptor = FetchDescriptor<DataLayer.PDFDocument>(
            predicate: #Predicate<DataLayer.PDFDocument> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).first
    }

    @discardableResult
    public func importPDF(
        from fileURL: URL,
        title: String? = nil,
        subject: Subject? = nil,
        notebook: Notebook? = nil
    ) throws -> DataLayer.PDFDocument {
        let receipt = try storage.copyFile(from: fileURL, in: .pdfs)
        let resolvedURL = storage.resolveURL(for: receipt.relativePath)

        var pageCount = 0
        var extractedText = ""
        #if canImport(PDFKit)
        if let pdfKitDoc = PDFKit.PDFDocument(url: resolvedURL) {
            pageCount = pdfKitDoc.pageCount
            var chunks: [String] = []
            let maxIndexedPages = min(pdfKitDoc.pageCount, 80)
            for idx in 0..<maxIndexedPages {
                if let pageText = pdfKitDoc.page(at: idx)?.string, !pageText.isEmpty {
                    chunks.append("[Trang \(idx + 1)] \(pageText)")
                }
            }
            extractedText = String(chunks.joined(separator: "\n").prefix(25_000))
        }
        #endif

        let originalName = fileURL.lastPathComponent
        let cleanTitle = (title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? fileURL.deletingPathExtension().lastPathComponent

        let asset = MediaAsset(
            kind: .pdf,
            fileName: originalName,
            mimeType: "application/pdf",
            localRelativePath: receipt.relativePath,
            fileSizeBytes: receipt.fileSizeBytes,
            checksumSHA256: receipt.checksumSHA256,
            deviceID: deviceID
        )
        asset.uploadState = .pendingUpload
        context.insert(asset)

        let doc = DataLayer.PDFDocument(
            title: cleanTitle,
            originalFileName: originalName,
            pageCount: pageCount,
            deviceID: deviceID
        )
        doc.localRelativePath = receipt.relativePath
        doc.checksumSHA256 = receipt.checksumSHA256
        doc.fileSizeBytes = receipt.fileSizeBytes
        doc.indexedTextSummary = extractedText
        doc.isTextIndexed = !extractedText.isEmpty
        context.insert(doc)

        doc.mediaAsset = asset
        doc.mediaAssetID = asset.id
        doc.subject = subject
        doc.subjectID = subject?.id
        doc.notebook = notebook
        doc.notebookID = notebook?.id

        try context.save()
        return doc
    }

    /// Creates a sample PDF on disk for quick testing or imports raw PDF bytes directly.
    @discardableResult
    public func importPDFData(
        _ data: Data,
        fileName: String,
        title: String,
        subject: Subject? = nil,
        notebook: Notebook? = nil
    ) throws -> DataLayer.PDFDocument {
        let receipt = try storage.saveData(data, fileName: fileName, in: .pdfs)
        let resolvedURL = storage.resolveURL(for: receipt.relativePath)

        var pageCount = 0
        var extractedText = ""
        #if canImport(PDFKit)
        if let pdfKitDoc = PDFKit.PDFDocument(url: resolvedURL) {
            pageCount = pdfKitDoc.pageCount
            for idx in 0..<min(pdfKitDoc.pageCount, 80) {
                if let pageText = pdfKitDoc.page(at: idx)?.string {
                    extractedText += "[Trang \(idx + 1)] \(pageText)\n"
                }
            }
            extractedText = String(extractedText.prefix(25_000))
        }
        #endif

        let asset = MediaAsset(
            kind: .pdf,
            fileName: fileName,
            mimeType: "application/pdf",
            localRelativePath: receipt.relativePath,
            fileSizeBytes: receipt.fileSizeBytes,
            checksumSHA256: receipt.checksumSHA256,
            deviceID: deviceID
        )
        asset.uploadState = .pendingUpload
        context.insert(asset)

        let doc = DataLayer.PDFDocument(
            title: title,
            originalFileName: fileName,
            pageCount: pageCount,
            deviceID: deviceID
        )
        doc.localRelativePath = receipt.relativePath
        doc.checksumSHA256 = receipt.checksumSHA256
        doc.fileSizeBytes = receipt.fileSizeBytes
        doc.indexedTextSummary = extractedText
        doc.isTextIndexed = !extractedText.isEmpty
        context.insert(doc)

        doc.mediaAsset = asset
        doc.mediaAssetID = asset.id
        doc.subject = subject
        doc.subjectID = subject?.id
        doc.notebook = notebook
        doc.notebookID = notebook?.id

        try context.save()
        return doc
    }

    public func resolveLocalURL(for document: DataLayer.PDFDocument) -> URL? {
        guard let rel = document.localRelativePath, !rel.isEmpty else { return nil }
        let url = storage.resolveURL(for: rel)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func updateLastReadPage(_ pageIndex: Int, for document: DataLayer.PDFDocument) throws {
        document.lastReadPageIndex = max(0, pageIndex)
        document.touch(deviceID: deviceID)
        try context.save()
    }

    @discardableResult
    public func addAnnotation(
        to document: DataLayer.PDFDocument,
        pageIndex: Int,
        kind: PDFAnnotationKind,
        colorHex: String,
        quotedText: String,
        noteText: String
    ) throws -> DataLayer.PDFAnnotation {
        let annotation = DataLayer.PDFAnnotation(
            pageIndex: pageIndex,
            kind: kind,
            colorHex: colorHex,
            quotedText: quotedText,
            noteText: noteText,
            deviceID: deviceID
        )
        context.insert(annotation)
        annotation.pdfDocument = document
        annotation.pdfDocumentID = document.id
        document.touch(deviceID: deviceID)
        try context.save()
        return annotation
    }

    public func activeAnnotations(for document: DataLayer.PDFDocument, onPage pageIndex: Int? = nil) -> [DataLayer.PDFAnnotation] {
        let active = (document.annotations ?? []).filter { !$0.isSoftDeleted }
        let filtered = pageIndex.map { idx in active.filter { $0.pageIndex == idx } } ?? active
        return filtered.sorted { lhs, rhs in
            if lhs.pageIndex != rhs.pageIndex { return lhs.pageIndex < rhs.pageIndex }
            return lhs.createdAt > rhs.createdAt
        }
    }

    public func deleteAnnotation(_ annotation: DataLayer.PDFAnnotation) throws {
        annotation.markSoftDeleted(deviceID: deviceID)
        try context.save()
    }

    public func softDelete(_ document: DataLayer.PDFDocument) throws {
        document.markSoftDeleted(deviceID: deviceID)
        for ann in document.annotations ?? [] where !ann.isSoftDeleted {
            ann.markSoftDeleted(deviceID: deviceID)
        }
        try context.save()
    }
}
