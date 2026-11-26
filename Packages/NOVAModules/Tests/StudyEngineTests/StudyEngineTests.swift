import Testing
import Foundation
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence
@testable import StudyEngine

@Suite("StudyEngine SM-2 Flashcards & Quiz Scoring Tests", .serialized)
struct StudyEngineTests {
    @Test("SM-2 Spaced Repetition increases intervals on Good/Easy and resets on Again")
    func sm2SchedulingAlgorithm() {
        let now = Date()
        let r1 = SpacedRepetitionEngine.calculateNextSchedule(
            easeFactor: 2.5, intervalDays: 0, repetitions: 0, lapses: 0, rating: .good, now: now
        )
        #expect(r1.repetitions == 1)
        #expect(r1.intervalDays == 1)

        let r2 = SpacedRepetitionEngine.calculateNextSchedule(
            easeFactor: r1.easeFactor, intervalDays: r1.intervalDays, repetitions: r1.repetitions, lapses: 0, rating: .good, now: now
        )
        #expect(r2.repetitions == 2)
        #expect(r2.intervalDays == 6)

        let r3 = SpacedRepetitionEngine.calculateNextSchedule(
            easeFactor: r2.easeFactor, intervalDays: r2.intervalDays, repetitions: r2.repetitions, lapses: 0, rating: .easy, now: now
        )
        #expect(r3.repetitions == 3)
        #expect(r3.intervalDays > r2.intervalDays)

        let lapse = SpacedRepetitionEngine.calculateNextSchedule(
            easeFactor: r3.easeFactor, intervalDays: r3.intervalDays, repetitions: r3.repetitions, lapses: 0, rating: .again, now: now
        )
        #expect(lapse.repetitions == 0)
        #expect(lapse.intervalDays == 1)
        #expect(lapse.lapses == 1)
        #expect(lapse.easeFactor >= SpacedRepetitionEngine.minimumEaseFactor)
    }

    @Test("QuizScoringEngine grades MCQ, True/False, Vietnamese Fill-in-the-Blank, and Short Answer accurately")
    @MainActor
    func quizScoringAllFormats() throws {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        let context = controller.container.mainContext
        let repo = StudyRepository(context: context, deviceID: "ipad-test")

        let quiz = try repo.createQuiz(title: "Kiểm tra Giải thuật", timeLimitMinutes: 10)
        let q1 = try repo.addQuestion(to: quiz, type: .multipleChoice, prompt: "Độ phức tạp Merge Sort?", choices: ["O(n)", "O(n log n)", "O(n^2)"], correctAnswer: "O(n log n)")
        let q2 = try repo.addQuestion(to: quiz, type: .trueFalse, prompt: "SwiftData chạy local-first?", choices: ["Đúng", "Sai"], correctAnswer: "Đúng")
        let q3 = try repo.addQuestion(to: quiz, type: .fillInTheBlank, prompt: "Thuật toán lặp lại ngắt quãng là ____", choices: [], correctAnswer: "SM-2")
        let q4 = try repo.addQuestion(to: quiz, type: .shortAnswer, prompt: "Vai trò của SHA-256?", choices: [], correctAnswer: "Kiểm tra toàn vẹn dữ liệu tệp")

        let outcome = try QuizScoringEngine.submitAttempt(
            for: quiz,
            submittedAnswers: [
                q1.id: "O(n log n)",
                q2.id: "dung",
                q3.id: "sm-2",
                q4.id: "Dùng để kiểm tra toàn vẹn tệp"
            ],
            deviceID: "ipad-test",
            in: context
        )

        #expect(outcome.report.accuracyPercentage == 100.0)
        #expect(outcome.attempt.earnedPoints == 4.0)
    }

    @Test("Flashcard review recording persists ReviewProgress and updates daily StudyStatistics")
    @MainActor
    func reviewUpdatesStatistics() throws {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()
        let context = controller.container.mainContext
        let repo = StudyRepository(context: context, deviceID: "ipad-test")

        let deck = try repo.createDeck(title: "Toán học")
        let card = try repo.createFlashcard(front: "Đạo hàm của sin(x)?", back: "cos(x)", in: deck)
        _ = try SpacedRepetitionEngine.recordReview(for: card, rating: .good, responseTimeSeconds: 3.5, deviceID: "ipad-test", in: context)

        #expect(card.repetitions == 1)
        let stats = try context.fetch(FetchDescriptor<StudyStatistics>())
        #expect(stats.first?.flashcardsReviewed == 1)
        #expect(stats.first?.flashcardsCorrect == 1)
    }
}
