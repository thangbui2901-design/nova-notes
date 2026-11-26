import Testing
import Foundation
import SwiftData
@testable import DataLayer

@Suite("DataLayer Schema & Relationship Tests")
struct DataLayerTests {
    @Test("NOVASchemaV1 registers all 32 required domain models")
    func schemaModelInventory() {
        #expect(NOVASchemaV1.models.count == 32)
        #expect(NOVAMigrationPlan.schemas.count == 1)
    }

    @Test("SwiftData in-memory container initializes with NOVASchemaV1 and persists connected learning graph")
    @MainActor
    func fullLearningGraphPersistence() throws {
        let schema = NOVAMigrationPlan.currentSchema
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: NOVAMigrationPlan.self, configurations: [config])
        let context = container.mainContext

        let template = PaperTemplate(name: "Cornell Test", style: .cornell, isBuiltIn: true)
        let subject = Subject(name: "Algorithms", detail: "Graph & DP study", colorHex: "#2563EB")
        let notebook = Notebook(title: "MIT 6.006", subject: subject, defaultPaperTemplate: template)
        let section = DataLayer.Section(title: "Shortest Paths", notebook: notebook)
        let page = NotePage(title: "Dijkstra Notes", plainTextContent: "Relax edges greedily.", notebook: notebook, section: section, paperTemplate: template)
        let tag = Tag(name: "Midterm")
        let noteTag = NoteTag(notePage: page, tag: tag)

        let pdfAsset = MediaAsset(
            kind: .pdf,
            fileName: "CLRS.pdf",
            mimeType: "application/pdf",
            localRelativePath: "pdfs/clrs.pdf",
            fileSizeBytes: 12_345_678,
            checksumSHA256: "abc123"
        )
        let pdf = DataLayer.PDFDocument(title: "CLRS", originalFileName: "CLRS.pdf", pageCount: 1312, subject: subject, notebook: notebook, mediaAsset: pdfAsset)
        let annotation = DataLayer.PDFAnnotation(pageIndex: 658, kind: .highlight, quotedText: "Dijkstra's algorithm", pdfDocument: pdf)

        let deck = FlashcardDeck(title: "Graph Flashcards", subject: subject)
        let card = Flashcard(frontText: "Dijkstra time complexity with binary heap?", backText: "O((V + E) log V)", deck: deck)
        let quiz = Quiz(title: "Shortest Path Quiz", subject: subject)
        let question = QuizQuestion(
            questionType: .multipleChoice,
            prompt: "Which algorithm handles negative edge weights?",
            choices: ["Dijkstra", "Bellman-Ford", "Prim", "Kruskal"],
            correctAnswer: "Bellman-Ford",
            explanation: "Bellman-Ford relaxes all edges V-1 times.",
            quiz: quiz
        )

        context.insert(template)
        context.insert(subject)
        context.insert(notebook)
        context.insert(section)
        context.insert(page)
        context.insert(tag)
        context.insert(noteTag)
        context.insert(pdfAsset)
        context.insert(pdf)
        context.insert(annotation)
        context.insert(deck)
        context.insert(card)
        context.insert(quiz)
        context.insert(question)
        try context.save()

        let fetchedSubjects = try context.fetch(FetchDescriptor<Subject>())
        #expect(fetchedSubjects.count == 1)
        #expect(fetchedSubjects.first?.notebooks?.count == 1)
        #expect(fetchedSubjects.first?.notebooks?.first?.sections?.count == 1)
        #expect(fetchedSubjects.first?.notebooks?.first?.notePages?.count == 1)
        #expect(fetchedSubjects.first?.pdfDocuments?.first?.annotations?.count == 1)
        #expect(fetchedSubjects.first?.flashcardDecks?.first?.flashcards?.count == 1)
        #expect(fetchedSubjects.first?.quizzes?.first?.questions?.count == 1)
        #expect(fetchedSubjects.first?.quizzes?.first?.questions?.first?.choices.count == 4)
    }
}
