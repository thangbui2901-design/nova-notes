import Foundation
import SwiftData
import AppCore
import DataLayer
import AssetManagement
#if canImport(Vision)
import Vision
#endif
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Persists PencilKit binary drawings via AssetStorageService and runs on-device Vision OCR (Vietnamese & English).
@MainActor
public final class DrawingService {
    private let context: ModelContext
    private let storage: AssetStorageService
    private let deviceID: String

    public init(context: ModelContext, storage: AssetStorageService = AssetStorageService(), deviceID: String) {
        self.context = context
        self.storage = storage
        self.deviceID = deviceID
    }

    public func fetchOrCreateDrawing(for page: NotePage) throws -> DrawingDocument {
        if let existing = (page.drawingDocuments ?? []).first(where: { !$0.isSoftDeleted }) {
            return existing
        }
        let doc = DrawingDocument(title: "\(page.title) · Viết tay", deviceID: deviceID)
        context.insert(doc)
        doc.notePage = page
        doc.notePageID = page.id
        try context.save()
        return doc
    }

    public func fetchDrawing(by id: UUID) throws -> DrawingDocument? {
        let targetID = id
        let descriptor = FetchDescriptor<DrawingDocument>(
            predicate: #Predicate<DrawingDocument> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).first
    }

    public func saveDrawingData(
        _ drawingData: Data,
        strokeCount: Int,
        canvasSize: CGSize,
        for document: DrawingDocument
    ) throws {
        let receipt: AssetStorageService.StoredAssetReceipt
        if let existingPath = document.drawingRelativePath, !existingPath.isEmpty {
            receipt = try storage.overwriteData(drawingData, atRelativePath: existingPath)
        } else {
            receipt = try storage.saveData(drawingData, fileName: "\(document.id.uuidString).pkdrawing", in: .drawings)
        }

        document.drawingRelativePath = receipt.relativePath
        document.checksumSHA256 = receipt.checksumSHA256
        document.strokeCount = strokeCount
        document.canvasWidth = Double(canvasSize.width)
        document.canvasHeight = Double(canvasSize.height)
        document.touch(deviceID: deviceID)

        if let existingAsset = document.mediaAsset {
            existingAsset.localRelativePath = receipt.relativePath
            existingAsset.fileSizeBytes = receipt.fileSizeBytes
            existingAsset.checksumSHA256 = receipt.checksumSHA256
            existingAsset.uploadState = .pendingUpload
            existingAsset.touch(deviceID: deviceID)
        } else {
            let asset = MediaAsset(
                kind: .pencilDrawing,
                fileName: "\(document.id.uuidString).pkdrawing",
                mimeType: "application/octet-stream",
                localRelativePath: receipt.relativePath,
                fileSizeBytes: receipt.fileSizeBytes,
                checksumSHA256: receipt.checksumSHA256,
                deviceID: deviceID
            )
            asset.uploadState = .pendingUpload
            context.insert(asset)
            asset.notePage = document.notePage
            asset.notePageID = document.notePage?.id
            document.mediaAsset = asset
            document.mediaAssetID = asset.id
        }

        try context.save()
    }

    public func loadDrawingData(for document: DrawingDocument) throws -> Data? {
        guard let path = document.drawingRelativePath, !path.isEmpty else { return nil }
        return try storage.readData(atRelativePath: path)
    }

    public func saveRecognizedOCRText(_ text: String, for document: DrawingDocument) throws {
        document.ocrExtractedText = text
        document.touch(deviceID: deviceID)
        if let page = document.notePage {
            page.recognizedHandwritingText = text
            page.touch(deviceID: deviceID)
        }
        try context.save()
    }

    /// Runs on-device Apple Vision handwriting OCR supporting both Vietnamese (vi-VN) and English (en-US).
    public nonisolated static func recognizeHandwriting(from cgImage: CGImage) async throws -> String {
        #if canImport(Vision)
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { req, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = req.results as? [VNRecognizedTextObservation] ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["vi-VN", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
        #else
        return ""
        #endif
    }
}
