import Testing
import Foundation
import SwiftData
@testable import DataLayer

@Suite("DataLayer Schema & Relationship Tests", .serialized)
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
        let config = ModelConfiguration(
            "DataLayerTests-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let template = PaperTemplate(name: "Cornell Test", style: .cornell, isBuiltIn: true)
        let subject = Subject(name: "Algorithms", detail: "Graph & DP study", colorHex: "#2563EB")
        let notebook = Notebook(title: "MIT 6.006")
        let section = DataLayer.Section(title: "Shortest Paths")
        let page = NotePage(title: "Dijkstra Notes", plainTextContent: "Relax edges greedily.")
        let tag = Tag(name: "Midterm")
        let noteTag = NoteTag()
        let pdfAsset = MediaAsset(
            kind: .pdf,
            fileName: "CLRS.pdf",
            mimeType: "application/pdf",
            localRelativePath: "pdfs/clrs.pdf",
            fileSizeBytes: 12_345_678,
            checksumSHA256: "abc123"
        )
        let pdf = DataLayer.PDFDocument(title: "CLRS", originalFileName: "CLRS.pdf", pageCount: 1312)
        let annotation = DataLayer.PDFAnnotation(pageIndex: 658, kind: .highlight, quotedText: "Dijkstra's algorithm")
        let deck = FlashcardDeck(title: "Graph Flashcards")
        let card = Flashcard(frontText: "Dijkstra time complexity with binary heap?", backText: "O((V + E) log V)")
        let quiz = Quiz(title: "Shortest Path Quiz")
        let question = QuizQuestion(
            questionType: .multipleChoice,
            prompt: "Which algorithm handles negative edge weights?",
            choices: ["Dijkstra", "Bellman-Ford", "Prim", "Kruskal"],
            correctAnswer: "Bellman-Ford",
            explanation: "Bellman-Ford relaxes all edges V-1 times."
        )

        // Insert all records into ModelContext before establishing SwiftData relationships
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

        notebook.subject = subject
        notebook.subjectID = subject.id
        notebook.defaultPaperTemplate = template
        notebook.defaultPaperTemplateID = template.id

        section.notebook = notebook
        section.notebookID = notebook.id

        page.notebook = notebook
        page.notebookID = notebook.id
        page.section = section
        page.sectionID = section.id
        page.paperTemplate = template
        page.paperTemplateID = template.id

        noteTag.notePage = page
        noteTag.notePageID = page.id
        noteTag.tag = tag
        noteTag.tagID = tag.id

        pdf.subject = subject
        pdf.subjectID = subject.id
        pdf.notebook = notebook
        pdf.notebookID = notebook.id
        pdf.mediaAsset = pdfAsset
        pdf.mediaAssetID = pdfAsset.id

        annotation.pdfDocument = pdf
        annotation.pdfDocumentID = pdf.id

        deck.subject = subject
        deck.subjectID = subject.id
        card.deck = deck
        card.deckID = deck.id

        quiz.subject = subject
        quiz.subjectID = subject.id
        question.quiz = quiz
        question.quizID = quiz.id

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
