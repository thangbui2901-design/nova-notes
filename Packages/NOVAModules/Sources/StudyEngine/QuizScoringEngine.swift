import Foundation
import SwiftData
import AppCore
import DataLayer

public struct QuestionGradeResult: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let questionID: UUID
    public let prompt: String
    public let submittedAnswer: String
    public let correctAnswer: String
    public let explanation: String
    public let isCorrect: Bool
    public let earnedPoints: Double
    public let maxPoints: Double

    public init(
        questionID: UUID,
        prompt: String,
        submittedAnswer: String,
        correctAnswer: String,
        explanation: String,
        isCorrect: Bool,
        earnedPoints: Double,
        maxPoints: Double
    ) {
        self.id = questionID
        self.questionID = questionID
        self.prompt = prompt
        self.submittedAnswer = submittedAnswer
        self.correctAnswer = correctAnswer
        self.explanation = explanation
        self.isCorrect = isCorrect
        self.earnedPoints = earnedPoints
        self.maxPoints = maxPoints
    }
}

public struct QuizGradingReport: Sendable, Equatable {
    public let earnedPoints: Double
    public let maxPoints: Double
    public let accuracyPercentage: Double
    public let itemResults: [QuestionGradeResult]
    public let analysisSummary: String
}

/// Evaluates all 4 quiz question formats and persists QuizAttempt records.
public enum QuizScoringEngine: Sendable {
    public static func grade(
        questions: [QuizQuestion],
        submittedAnswers: [UUID: String]
    ) -> QuizGradingReport {
        var results: [QuestionGradeResult] = []
        var earned = 0.0
        var maxPts = 0.0

        for question in questions.sorted(by: { $0.orderIndex < $1.orderIndex }) {
            let submitted = (submittedAnswers[question.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let isCorrect = evaluateAnswer(
                submitted: submitted,
                expected: question.correctAnswer,
                type: question.questionType
            )
            let pts = isCorrect ? question.points : 0.0
            earned += pts
            maxPts += question.points

            results.append(QuestionGradeResult(
                questionID: question.id,
                prompt: question.prompt,
                submittedAnswer: submitted,
                correctAnswer: question.correctAnswer,
                explanation: question.explanation,
                isCorrect: isCorrect,
                earnedPoints: pts,
                maxPoints: question.points
            ))
        }

        let accuracy = maxPts > 0 ? (earned / maxPts) * 100.0 : 0.0
        let wrongCount = results.filter { !$0.isCorrect }.count
        let summary: String
        switch accuracy {
        case 90...100:
            summary = "Xuất sắc! Bạn nắm vững kiến thức (\(Int(accuracy.rounded()))%). Chỉ còn \(wrongCount) câu cần xem lại."
        case 70..<90:
            summary = "Khá tốt (\(Int(accuracy.rounded()))%). Hãy ôn lại \(wrongCount) câu trả lời sai và tạo flashcard cho các ý chưa chắc."
        default:
            summary = "Cần ôn tập thêm (\(Int(accuracy.rounded()))%). Đọc lại giải thích chi tiết ở \(wrongCount) câu sai và nhờ NOVA AI giải thích từng bước."
        }

        return QuizGradingReport(
            earnedPoints: earned,
            maxPoints: maxPts,
            accuracyPercentage: accuracy,
            itemResults: results,
            analysisSummary: summary
        )
    }

    public static func evaluateAnswer(
        submitted: String,
        expected: String,
        type: QuizQuestionType
    ) -> Bool {
        let normSub = normalize(submitted)
        let normExp = normalize(expected)
        guard !normSub.isEmpty, !normExp.isEmpty else { return false }

        switch type {
        case .multipleChoice, .trueFalse, .fillInTheBlank:
            return normSub == normExp
        case .shortAnswer:
            if normSub == normExp || normSub.contains(normExp) { return true }
            let expWords = Set(normExp.split(separator: " ").map(String.init).filter { $0.count > 2 })
            guard !expWords.isEmpty else { return normSub == normExp }
            let subWords = Set(normSub.split(separator: " ").map(String.init))
            let overlap = expWords.intersection(subWords).count
            return Double(overlap) / Double(expWords.count) >= 0.5
        }
    }

    private static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    @MainActor
    @discardableResult
    public static func submitAttempt(
        for quiz: Quiz,
        submittedAnswers: [UUID: String],
        deviceID: String,
        in context: ModelContext
    ) throws -> (attempt: QuizAttempt, report: QuizGradingReport) {
        let activeQuestions = (quiz.questions ?? []).filter { !$0.isSoftDeleted }
        let report = grade(questions: activeQuestions, submittedAnswers: submittedAnswers)

        let attempt = QuizAttempt(
            earnedPoints: report.earnedPoints,
            maxPoints: report.maxPoints,
            deviceID: deviceID
        )
        attempt.completedAt = Date()
        attempt.accuracyPercentage = report.accuracyPercentage
        attempt.analysisSummary = report.analysisSummary

        let stringKeyed = Dictionary(uniqueKeysWithValues: submittedAnswers.map { ($0.key.uuidString, $0.value) })
        if let data = try? JSONEncoder().encode(stringKeyed),
           let json = String(data: data, encoding: .utf8) {
            attempt.submittedAnswersJSON = json
        }

        context.insert(attempt)
        attempt.quiz = quiz
        attempt.quizID = quiz.id

        try StudyStatisticsUpdater.recordQuizCompleted(
            scorePercentage: report.accuracyPercentage,
            deviceID: deviceID,
            in: context
        )

        try context.save()
        return (attempt, report)
    }
}
