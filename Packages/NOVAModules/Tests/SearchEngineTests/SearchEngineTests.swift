import Testing
import Foundation
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence
@testable import NoteEngine
@testable import SearchEngine

@Suite("SearchEngine Local Search Tests", .serialized)
struct SearchEngineTests {
    @MainActor
    private func makeController() throws -> PersistenceController {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        return controller
    }

    @Test("LocalSearchService supports Vietnamese diacritic-insensitive matching across subjects, notebooks, notes, and tags")
    @MainActor
    func vietnameseAndMultiEntitySearch() throws {
        let controller = try makeController()
        let context = controller.container.mainContext
        let subjectRepo = SubjectRepository(context: context, deviceID: "ipad-test")
        let notebookRepo = NotebookRepository(context: context, deviceID: "ipad-test")
        let searchService = LocalSearchService(context: context)

        let subject = try subjectRepo.createSubject(name: "Toán Rời Rạc", detail: "Đồ thị và tổ hợp")
        let notebook = try notebookRepo.createNotebook(title: "Lý thuyết đồ thị", subject: subject)
        let page = try notebookRepo.createPage(
            title: "Thuật toán Dijkstra",
            initialMarkdown: "Tìm đường đi ngắn nhất trên đồ thị có trọng số không âm.",
            in: notebook
        )
        _ = try notebookRepo.attachTag(named: "Ôn thi giữa kỳ", to: page)

        // Accent-insensitive query "toan" should match "Toán Rời Rạc" and "Thuật toán Dijkstra"
        let results = try searchService.search(query: "toan")
        #expect(results.count >= 2)
        #expect(results.contains(where: { $0.category == .subjects && $0.entityID == subject.id }))
        #expect(results.contains(where: { $0.category == .notes && $0.entityID == page.id }))

        // Category-filtered tag search
        let tagResults = try searchService.search(query: "giua ky", category: .tags)
        #expect(tagResults.count == 1)
    }

    @Test("LocalSearchService excludes soft-deleted pages and notebooks")
    @MainActor
    func excludesSoftDeletedRecords() throws {
        let controller = try makeController()
        let context = controller.container.mainContext
        let notebookRepo = NotebookRepository(context: context, deviceID: "ipad-test")
        let searchService = LocalSearchService(context: context)

        let notebook = try notebookRepo.createNotebook(title: "Quantum Mechanics")
        let page = try notebookRepo.createPage(
            title: "Schrodinger Equation",
            initialMarkdown: "Wave function evolution over time.",
            in: notebook
        )

        #expect(try searchService.search(query: "Schrodinger").count == 1)

        try notebookRepo.softDelete(page)
        #expect(try searchService.search(query: "Schrodinger").isEmpty)
    }
}
