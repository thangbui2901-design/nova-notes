import Foundation
import SwiftData
import AppCore

/// Collection of spaced-repetition flashcards organized by subject or topic.
@Model
public final class FlashcardDeck: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var detail: String = ""
    public var colorHex: String = "#059669"
    public var dailyNewCardLimit: Int = 20
    public var isAIGenerated: Bool = false

    public var subjectID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil

    @Relationship(deleteRule: .nullify, inverse: \Flashcard.deck)
    public var flashcards: [Flashcard]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        detail: String = "",
        colorHex: String = "#059669",
        dailyNewCardLimit: Int = 20,
        isAIGenerated: Bool = false,
        subject: Subject? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.colorHex = HexColorValidator.normalizedHex(colorHex)
        self.dailyNewCardLimit = dailyNewCardLimit
        self.isAIGenerated = isAIGenerated
        self.subject = subject
        self.subjectID = subject?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Individual flashcard with SM-2 spaced repetition state and source provenance.
@Model
public final class Flashcard: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var frontText: String = ""
    public var backText: String = ""
    public var hintText: String = ""
    public var explanationText: String = ""
    public var topicTag: String = ""
    public var isAIGenerated: Bool = false
    public var isSuspended: Bool = false

    // SM-2 Scheduling fields
    public var easeFactor: Double = 2.5
    public var intervalDays: Int = 0
    public var repetitions: Int = 0
    public var lapses: Int = 0
    public var nextReviewDate: Date = Date()
    public var lastReviewedAt: Date? = nil

    // Source linkage
    public var deckID: UUID? = nil
    public var sourceNotePageID: UUID? = nil
    public var sourcePDFDocumentID: UUID? = nil
    public var sourcePageNumber: Int? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var deck: FlashcardDeck? = nil

    @Relationship(deleteRule: .nullify, inverse: \ReviewProgress.flashcard)
    public var reviewProgresses: [ReviewProgress]? = []

    public init(
        id: UUID = UUID(),
        frontText: String,
        backText: String,
        hintText: String = "",
        explanationText: String = "",
        topicTag: String = "",
        isAIGenerated: Bool = false,
        deck: FlashcardDeck? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.frontText = frontText
        self.backText = backText
        self.hintText = hintText
        self.explanationText = explanationText
        self.topicTag = topicTag
        self.isAIGenerated = isAIGenerated
        self.deck = deck
        self.deckID = deck?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Historical review log entry for spaced repetition analytics and retention modeling.
@Model
public final class ReviewProgress: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var ratingRaw: Int = FlashcardRating.good.rawValue
    public var responseTimeSeconds: Double = 0
    public var previousIntervalDays: Int = 0
    public var newIntervalDays: Int = 1
    public var newEaseFactor: Double = 2.5
    public var reviewedAt: Date = Date()

    public var flashcardID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var flashcard: Flashcard? = nil

    public var rating: FlashcardRating {
        get { FlashcardRating(rawValue: ratingRaw) ?? .good }
        set { ratingRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        rating: FlashcardRating,
        responseTimeSeconds: Double = 0,
        previousIntervalDays: Int = 0,
        newIntervalDays: Int = 1,
        newEaseFactor: Double = 2.5,
        flashcard: Flashcard? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.ratingRaw = rating.rawValue
        self.responseTimeSeconds = responseTimeSeconds
        self.previousIntervalDays = previousIntervalDays
        self.newIntervalDays = newIntervalDays
        self.newEaseFactor = newEaseFactor
        self.flashcard = flashcard
        self.flashcardID = flashcard?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Interactive practice quiz supporting multiple question formats.
@Model
public final class Quiz: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var topicDescription: String = ""
    public var timeLimitMinutes: Int = 0
    public var isAIGenerated: Bool = false

    public var subjectID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil

    @Relationship(deleteRule: .nullify, inverse: \QuizQuestion.quiz)
    public var questions: [QuizQuestion]? = []

    @Relationship(deleteRule: .nullify, inverse: \QuizAttempt.quiz)
    public var attempts: [QuizAttempt]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        topicDescription: String = "",
        timeLimitMinutes: Int = 0,
        isAIGenerated: Bool = false,
        subject: Subject? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.topicDescription = topicDescription
        self.timeLimitMinutes = timeLimitMinutes
        self.isAIGenerated = isAIGenerated
        self.subject = subject
        self.subjectID = subject?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Individual quiz question supporting MCQ, True/False, Fill-in-the-Blank, and Short Answer.
@Model
public final class QuizQuestion: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var orderIndex: Int = 0
    public var questionTypeRaw: String = QuizQuestionType.multipleChoice.rawValue
    public var prompt: String = ""
    /// JSON-encoded array of choice strings for CloudKit scalar compatibility.
    public var choicesJSON: String = "[]"
    public var correctAnswer: String = ""
    public var explanation: String = ""
    public var points: Double = 1.0
    public var sourceReferenceExcerpt: String = ""

    public var quizID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var quiz: Quiz? = nil

    public var questionType: QuizQuestionType {
        get { QuizQuestionType(rawValue: questionTypeRaw) ?? .multipleChoice }
        set { questionTypeRaw = newValue.rawValue }
    }

    public var choices: [String] {
        get {
            guard let data = choicesJSON.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([String].self, from: data) else {
                return []
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue),
               let encoded = String(data: data, encoding: .utf8) {
                choicesJSON = encoded
            }
        }
    }

    public init(
        id: UUID = UUID(),
        orderIndex: Int = 0,
        questionType: QuizQuestionType = .multipleChoice,
        prompt: String,
        choices: [String] = [],
        correctAnswer: String,
        explanation: String = "",
        points: Double = 1.0,
        quiz: Quiz? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.orderIndex = orderIndex
        self.questionTypeRaw = questionType.rawValue
        self.prompt = prompt
        self.correctAnswer = correctAnswer
        self.explanation = explanation
        self.points = points
        self.quiz = quiz
        self.quizID = quiz?.id
        self.lastModifiedDeviceID = deviceID
        if let data = try? JSONEncoder().encode(choices),
           let encoded = String(data: data, encoding: .utf8) {
            self.choicesJSON = encoded
        }
    }
}

/// Completed or in-progress user attempt on a Quiz.
@Model
public final class QuizAttempt: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var startedAt: Date = Date()
    public var completedAt: Date? = nil
    public var earnedPoints: Double = 0
    public var maxPoints: Double = 0
    public var accuracyPercentage: Double = 0
    /// JSON-encoded dictionary mapping QuizQuestion UUID string -> submitted answer string.
    public var submittedAnswersJSON: String = "{}"
    public var analysisSummary: String = ""

    public var quizID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var quiz: Quiz? = nil

    public init(
        id: UUID = UUID(),
        earnedPoints: Double = 0,
        maxPoints: Double = 0,
        quiz: Quiz? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.earnedPoints = earnedPoints
        self.maxPoints = maxPoints
        self.accuracyPercentage = maxPoints > 0 ? (earnedPoints / maxPoints) * 100.0 : 0
        self.quiz = quiz
        self.quizID = quiz?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Timed focus or study session used for Pomodoro tracking and learning analytics.
@Model
public final class StudySession: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var kindRaw: String = StudySessionKind.pomodoroFocus.rawValue
    public var startedAt: Date = Date()
    public var endedAt: Date? = nil
    public var durationSeconds: Int = 0
    public var focusNotes: String = ""
    public var cardsReviewedCount: Int = 0
    public var pagesStudiedCount: Int = 0

    public var subjectID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil

    public var kind: StudySessionKind {
        get { StudySessionKind(rawValue: kindRaw) ?? .pomodoroFocus }
        set { kindRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        kind: StudySessionKind = .pomodoroFocus,
        startedAt: Date = Date(),
        durationSeconds: Int = 0,
        subject: Subject? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.startedAt = startedAt
        self.durationSeconds = durationSeconds
        self.subject = subject
        self.subjectID = subject?.id
        self.lastModifiedDeviceID = deviceID
    }
}
