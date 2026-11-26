import Foundation
import SwiftData
import DataLayer

public struct ReconciliationReport: Sendable, Equatable {
    public let notebooksRelinked: Int
    public let sectionsRelinked: Int
    public let notePagesRelinked: Int
    public let pdfAnnotationsRelinked: Int
    public let flashcardsRelinked: Int
    public let quizQuestionsRelinked: Int
    public let aiMessagesRelinked: Int

    public var totalRelinkedCount: Int {
        notebooksRelinked +
        sectionsRelinked +
        notePagesRelinked +
        pdfAnnotationsRelinked +
        flashcardsRelinked +
        quizQuestionsRelinked +
        aiMessagesRelinked
    }

    public static let empty = ReconciliationReport(
        notebooksRelinked: 0,
        sectionsRelinked: 0,
        notePagesRelinked: 0,
        pdfAnnotationsRelinked: 0,
        flashcardsRelinked: 0,
        quizQuestionsRelinked: 0,
        aiMessagesRelinked: 0
    )
}

/// Repairs relationships when CloudKit delivers child records before their parent records arrive.
public enum RelationshipReconciler {
    @MainActor
    public static func reconcileAll(in context: ModelContext, deviceID: String) throws -> ReconciliationReport {
        let subjectsByID = Dictionary(
            try context.fetch(FetchDescriptor<Subject>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )
        let notebooksByID = Dictionary(
            try context.fetch(FetchDescriptor<Notebook>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )
        let sectionsByID = Dictionary(
            try context.fetch(FetchDescriptor<DataLayer.Section>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )
        let pdfsByID = Dictionary(
            try context.fetch(FetchDescriptor<DataLayer.PDFDocument>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )
        let decksByID = Dictionary(
            try context.fetch(FetchDescriptor<FlashcardDeck>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )
        let quizzesByID = Dictionary(
            try context.fetch(FetchDescriptor<Quiz>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )
        let conversationsByID = Dictionary(
            try context.fetch(FetchDescriptor<AIConversation>()).map { ($0.id, $0) },
            uniquingKeysWith: { $0.updatedAt >= $1.updatedAt ? $0 : $1 }
        )

        var notebooksRelinked = 0
        for notebook in notebooksByID.values where notebook.subject == nil {
            if let targetID = notebook.subjectID, let subject = subjectsByID[targetID] {
                notebook.subject = subject
                notebook.touch(deviceID: deviceID)
                notebooksRelinked += 1
            }
        }

        var sectionsRelinked = 0
        for section in sectionsByID.values where section.notebook == nil {
            if let targetID = section.notebookID, let notebook = notebooksByID[targetID] {
                section.notebook = notebook
                section.touch(deviceID: deviceID)
                sectionsRelinked += 1
            }
        }

        var notePagesRelinked = 0
        for page in try context.fetch(FetchDescriptor<NotePage>()) {
            var changed = false
            if page.notebook == nil, let nbID = page.notebookID, let nb = notebooksByID[nbID] {
                page.notebook = nb
                changed = true
            }
            if page.section == nil, let secID = page.sectionID, let sec = sectionsByID[secID] {
                page.section = sec
                changed = true
            }
            if changed {
                page.touch(deviceID: deviceID)
                notePagesRelinked += 1
            }
        }

        var pdfAnnotationsRelinked = 0
        for annotation in try context.fetch(FetchDescriptor<DataLayer.PDFAnnotation>()) where annotation.pdfDocument == nil {
            if let pdfID = annotation.pdfDocumentID, let pdf = pdfsByID[pdfID] {
                annotation.pdfDocument = pdf
                annotation.touch(deviceID: deviceID)
                pdfAnnotationsRelinked += 1
            }
        }

        var flashcardsRelinked = 0
        for card in try context.fetch(FetchDescriptor<Flashcard>()) where card.deck == nil {
            if let deckID = card.deckID, let deck = decksByID[deckID] {
                card.deck = deck
                card.touch(deviceID: deviceID)
                flashcardsRelinked += 1
            }
        }

        var quizQuestionsRelinked = 0
        for question in try context.fetch(FetchDescriptor<QuizQuestion>()) where question.quiz == nil {
            if let quizID = question.quizID, let quiz = quizzesByID[quizID] {
                question.quiz = quiz
                question.touch(deviceID: deviceID)
                quizQuestionsRelinked += 1
            }
        }

        var aiMessagesRelinked = 0
        for message in try context.fetch(FetchDescriptor<AIMessage>()) where message.conversation == nil {
            if let convID = message.conversationID, let conv = conversationsByID[convID] {
                message.conversation = conv
                message.touch(deviceID: deviceID)
                aiMessagesRelinked += 1
            }
        }

        let report = ReconciliationReport(
            notebooksRelinked: notebooksRelinked,
            sectionsRelinked: sectionsRelinked,
            notePagesRelinked: notePagesRelinked,
            pdfAnnotationsRelinked: pdfAnnotationsRelinked,
            flashcardsRelinked: flashcardsRelinked,
            quizQuestionsRelinked: quizQuestionsRelinked,
            aiMessagesRelinked: aiMessagesRelinked
        )

        if report.totalRelinkedCount > 0 {
            try context.save()
        }
        return report
    }
}
