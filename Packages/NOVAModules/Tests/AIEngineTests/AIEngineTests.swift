import Testing
import Foundation
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence
@testable import NoteEngine
@testable import AIEngine

@Suite("AIEngine Privacy, Grounding & Output Validation Tests", .serialized)
struct AIEngineTests {
    @Test("ExternalConfiguredAIProvider refuses to transmit private content without explicit consent")
    func externalProviderEnforcesConsentGate() async {
        let provider = ExternalConfiguredAIProvider(
            endpointURLString: "https://example.invalid/v1/chat/completions",
            apiKey: "test-placeholder-only"
        )
        let request = AIGenerationRequest(
            taskIdentifier: "summarize",
            systemInstruction: "Summarize",
            prompt: "Private personal notebook"
        )
        let noConsent = AIConsentPolicy(allowExternalCloudAI: false, consentedAt: nil)

        await #expect(throws: NOVAError.aiExternalConsentRequired) {
            _ = try await provider.generate(request: request, consentPolicy: noConsent)
        }
    }

    @Test("NOVAAIService generates grounded summaries, editable flashcards, quizzes, mind maps, and study plans locally")
    @MainActor
    func endToEndLocalAIWorkflow() async throws {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        let context = controller.container.mainContext

        let notebookRepo = NotebookRepository(context: context, deviceID: "ipad-test")
        let nb = try notebookRepo.createNotebook(title: "Sinh học tế bào")
        let page = try notebookRepo.createPage(
            title: "Quang hợp",
            initialMarkdown: "Quang hợp: quá trình thực vật chuyển đổi quang năng thành hóa năng. Diệp lục hấp thụ ánh sáng đỏ và xanh lam. Pha sáng diễn ra tại màng thylakoid tạo ATP và NADPH.",
            in: nb
        )

        let aiService = NOVAAIService(context: context, deviceID: "ipad-test")
        let citation = AISourceCitation(
            sourceEntityType: "NotePage",
            sourceEntityID: page.id,
            sourceTitle: page.title,
            excerpt: page.plainTextContent
        )

        let summary = try await aiService.summarize(
            title: page.title,
            sourceText: page.plainTextContent,
            sourceEntityType: "NotePage",
            sourceEntityID: page.id,
            citations: [citation]
        )
        #expect(!summary.summaryMarkdown.isEmpty)
        #expect((summary.sourceReferences ?? []).count == 1)

        let cardDrafts = aiService.generateFlashcardDrafts(from: page.plainTextContent, topic: page.title)
        #expect(!cardDrafts.isEmpty)
        let savedDeck = try aiService.saveApprovedFlashcards(cardDrafts, deckTitle: "AI · Quang hợp")
        #expect((savedDeck.flashcards ?? []).count == cardDrafts.count)

        let quizDrafts = aiService.generateQuizDrafts(from: page.plainTextContent, topic: page.title)
        #expect(quizDrafts.count == 4)
        let savedQuiz = try aiService.saveGeneratedQuiz(title: "Quiz Quang hợp", drafts: quizDrafts)
        #expect((savedQuiz.questions ?? []).count == 4)

        let mindMap = try aiService.generateMindMap(from: page.plainTextContent, rootTitle: "Quang hợp")
        #expect(!mindMap.root.children.isEmpty)
        #expect(mindMap.material.kind == .mindMapJSON)

        let schedule = try aiService.generateStudyPlan(goalTitle: "Thi Sinh học", topics: ["Quang hợp", "Hô hấp tế bào"], days: 7)
        #expect((schedule.tasks ?? []).count == 2)

        let rag = try await aiService.knowledgeSearch(query: "Quang hop")
        #expect(rag.citations.contains(where: { $0.sourceEntityID == page.id }))
    }
}
