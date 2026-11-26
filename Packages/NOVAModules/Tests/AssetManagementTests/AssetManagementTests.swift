import Testing
import Foundation
import CoreGraphics
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence
@testable import AssetManagement
@testable import PDFEngine
@testable import DrawingEngine

@Suite("AssetManagement, PDFEngine & DrawingEngine Tests", .serialized)
struct AssetManagementTests {
    private func makeTempStorage() -> AssetStorageService {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nova-asset-test-\(UUID().uuidString)", isDirectory: true)
        return AssetStorageService(baseDirectoryURL: dir)
    }

    @Test("AssetStorageService computes SHA-256 and detects corrupted files")
    func sha256IntegrityVerification() throws {
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectoryURL) }

        let originalData = Data("NOVA Notes personal textbook binary payload".utf8)
        let receipt = try storage.saveData(originalData, fileName: "sample.bin", in: .attachments)

        try storage.verifyIntegrity(atRelativePath: receipt.relativePath, expectedSHA256: receipt.checksumSHA256)
        #expect(storage.totalStorageBytes() == Int64(originalData.count))

        // Corrupt the file on disk and verify integrity check fails with assetIntegrityMismatch
        _ = try storage.overwriteData(Data("tampered".utf8), atRelativePath: receipt.relativePath)
        #expect(throws: NOVAError.self) {
            try storage.verifyIntegrity(atRelativePath: receipt.relativePath, expectedSHA256: receipt.checksumSHA256)
        }
    }

    @Test("DrawingService persists binary drawing and OCR text onto NotePage")
    @MainActor
    func drawingPersistenceAndOCRUpdate() throws {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        let context = controller.container.mainContext
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectoryURL) }

        let page = NotePage(title: "Vẽ sơ đồ mạch điện", deviceID: "ipad-test")
        context.insert(page)
        try context.save()

        let service = DrawingService(context: context, storage: storage, deviceID: "ipad-test")
        let doc = try service.fetchOrCreateDrawing(for: page)
        let payload = Data([0x01, 0x02, 0x03, 0x04])
        try service.saveDrawingData(payload, strokeCount: 12, canvasSize: CGSize(width: 768, height: 1024), for: doc)

        let loaded = try service.loadDrawingData(for: doc)
        #expect(loaded == payload)
        #expect(doc.strokeCount == 12)
        #expect(doc.mediaAsset?.uploadState == .pendingUpload)

        try service.saveRecognizedOCRText("Định luật Ohm U = I * R", for: doc)
        #expect(page.recognizedHandwritingText == "Định luật Ohm U = I * R")
    }

    @Test("PDFStorageService imports PDF data and stores persistent annotations")
    @MainActor
    func pdfImportAndAnnotations() throws {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        let context = controller.container.mainContext
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectoryURL) }

        let service = PDFStorageService(context: context, storage: storage, deviceID: "ipad-test")
        let pdf = try service.importPDFData(Data("%PDF-1.4\n%%EOF".utf8), fileName: "lecture.pdf", title: "Bài giảng UI/UX")
        #expect(pdf.title == "Bài giảng UI/UX")
        #expect(pdf.mediaAsset != nil)

        _ = try service.addAnnotation(
            to: pdf,
            pageIndex: 0,
            kind: .highlight,
            colorHex: "#F59E0B",
            quotedText: "Trải nghiệm người dùng là yếu tố quan trọng nhất",
            noteText: "Nhớ ôn cho câu hỏi mở"
        )
        #expect(service.activeAnnotations(for: pdf).count == 1)
    }
}
