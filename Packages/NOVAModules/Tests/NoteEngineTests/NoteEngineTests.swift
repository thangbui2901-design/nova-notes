import Testing
import Foundation
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence
@testable import NoteEngine

@Suite("NoteEngine Repository & Formatting Tests", .serialized)
struct NoteEngineTests {
    @MainActor
    private func makeController() throws -> PersistenceController {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        return controller
    }

    @Test("Notebook, Section, and NotePage CRUD with automatic page indexing and template inheritance")
    @MainActor
    func notebookSectionAndPageLifecycle() throws {
        let controller = try makeController()
        let context = controller.container.mainContext
        let subjectRepo = SubjectRepository(context: context, deviceID: "ipad-test")
        let notebookRepo = NotebookRepository(context: context, deviceID: "ipad-test")

        let subject = try subjectRepo.createSubject(name: "Giải tích 1", colorHex: "#2563EB")
        let notebook = try notebookRepo.createNotebook(title: "Bài giảng Tuần 1-5", subject: subject)
        #expect(notebook.defaultPaperTemplate != nil)

        let section = try notebookRepo.createSection(title: "Chương 1: Giới hạn", in: notebook)
        let page1 = try notebookRepo.createPage(
            title: "Định nghĩa giới hạn",
            initialMarkdown: "# Giới hạn dãy số\n- Hội tụ khi n tiến tới vô cùng",
            in: notebook,
            section: section
        )
        let page2 = try notebookRepo.createPage(title: "", in: notebook, section: section)

        #expect(page1.pageIndex == 0)
        #expect(page2.pageIndex == 1)
        #expect(page2.title == "Page 2")
        #expect(page1.paperTemplate?.id == notebook.defaultPaperTemplate?.id)
        #expect(page1.plainTextContent.contains("Giới hạn dãy số"))

        try notebookRepo.toggleBookmark(page1)
        let bookmarked = try notebookRepo.fetchBookmarkedPages()
        #expect(bookmarked.count == 1)
        #expect(bookmarked.first?.id == page1.id)
    }

    @Test("Tag attachment deduplicates case-insensitively and detaches cleanly via soft-delete")
    @MainActor
    func tagAttachmentAndDetachment() throws {
        let controller = try makeController()
        let context = controller.container.mainContext
        let notebookRepo = NotebookRepository(context: context, deviceID: "ipad-test")

        let notebook = try notebookRepo.createNotebook(title: "Biology")
        let page = try notebookRepo.createPage(title: "Cell Division", in: notebook)

        let tag1 = try notebookRepo.attachTag(named: "Exam", to: page)
        let tag2 = try notebookRepo.attachTag(named: "exam", to: page)
        #expect(tag1.id == tag2.id)
        #expect(notebookRepo.activeTags(for: page).count == 1)

        try notebookRepo.detachTag(tag1, from: page)
        #expect(notebookRepo.activeTags(for: page).isEmpty)
    }

    @Test("NoteFormattingService strips Markdown and counts Vietnamese words accurately")
    func markdownStrippingAndWordCount() {
        let md = """
        # Định lý Pytago
        - [ ] Xem lại **chứng minh hình học**
        > Tổng bình phương hai cạnh góc vuông bằng bình phương cạnh huyền.
        """
        let plain = NoteFormattingService.stripMarkdownToPlainText(md)
        #expect(!plain.contains("#"))
        #expect(!plain.contains("**"))
        #expect(plain.contains("Định lý Pytago"))
        #expect(NoteFormattingService.wordCount(of: plain) >= 15)
        #expect(NoteFormattingService.estimatedReadingMinutes(for: plain) == 1)
    }
}
