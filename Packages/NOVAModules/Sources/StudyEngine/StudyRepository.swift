import Foundation
import SwiftData
import AppCore
import DataLayer

/// Updates daily StudyStatistics records without unique constraints (CloudKit-safe).
public enum StudyStatisticsUpdater {
    public static func dayKey(for date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    @MainActor
    public static func fetchOrCreateTodayStats(
        deviceID: String,
        in context: ModelContext,
        at date: Date = Date()
    ) throws -> StudyStatistics {
        let key = dayKey(for: date)
        let descriptor = FetchDescriptor<StudyStatistics>(
            predicate: #Predicate<StudyStatistics> { $0.isSoftDeleted == false && $0.dayKey == key }
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }
        let stats = StudyStatistics(dayKey: key, totalStudySeconds: 0, deviceID: deviceID)
        context.insert(stats)
        return stats
    }

    @MainActor
    public static func recordFlashcardReview(
        wasCorrect: Bool,
        deviceID: String,
        in context: ModelContext,
        at date: Date = Date()
    ) throws {
        let stats = try fetchOrCreateTodayStats(deviceID: deviceID, in: context, at: date)
        stats.flashcardsReviewed += 1
        if wasCorrect { stats.flashcardsCorrect += 1 }
        stats.touch(deviceID: deviceID, at: date)
    }

    @MainActor
    public static func recordQuizCompleted(
        scorePercentage: Double,
        deviceID: String,
        in context: ModelContext,
        at date: Date = Date()
    ) throws {
        let stats = try fetchOrCreateTodayStats(deviceID: deviceID, in: context, at: date)
        let prevCount = Double(stats.quizzesCompleted)
        stats.quizzesCompleted += 1
        stats.averageQuizScore = ((stats.averageQuizScore * prevCount) + scorePercentage) / Double(stats.quizzesCompleted)
        stats.touch(deviceID: deviceID, at: date)
    }

    @MainActor
    public static func recordStudyDuration(
        seconds: Int,
        deviceID: String,
        in context: ModelContext,
        at date: Date = Date()
    ) throws {
        let stats = try fetchOrCreateTodayStats(deviceID: deviceID, in: context, at: date)
        stats.totalStudySeconds += max(0, seconds)
        stats.touch(deviceID: deviceID, at: date)
    }
}

/// Unified CRUD repository for Flashcards, Quizzes, Tasks, Goals, Schedules, and StudySessions.
@MainActor
public final class StudyRepository {
    private let context: ModelContext
    private let deviceID: String

    public init(context: ModelContext, deviceID: String) {
        self.context = context
        self.deviceID = deviceID
    }

    // MARK: - Flashcards

    public func fetchDecks() throws -> [FlashcardDeck] {
        let descriptor = FetchDescriptor<FlashcardDeck>(
            predicate: #Predicate<FlashcardDeck> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\FlashcardDeck.updatedAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    public func fetchDeck(by id: UUID) throws -> FlashcardDeck? {
        let targetID = id
        let descriptor = FetchDescriptor<FlashcardDeck>(
            predicate: #Predicate<FlashcardDeck> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).first
    }

    @discardableResult
    public func createDeck(
        title: String,
        detail: String = "",
        colorHex: String = "#10B981",
        isAIGenerated: Bool = false,
        subject: Subject? = nil
    ) throws -> FlashcardDeck {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            throw NOVAError.validationFailed(field: "Tên bộ thẻ", message: "Tên bộ thẻ không được để trống.")
        }
        let deck = FlashcardDeck(
            title: cleanTitle,
            detail: detail,
            colorHex: colorHex,
            isAIGenerated: isAIGenerated,
            deviceID: deviceID
        )
        context.insert(deck)
        deck.subject = subject
        deck.subjectID = subject?.id
        try context.save()
        return deck
    }

    @discardableResult
    public func createFlashcard(
        front: String,
        back: String,
        hint: String = "",
        explanation: String = "",
        topicTag: String = "",
        isAIGenerated: Bool = false,
        in deck: FlashcardDeck
    ) throws -> Flashcard {
        let card = Flashcard(
            frontText: front.trimmingCharacters(in: .whitespacesAndNewlines),
            backText: back.trimmingCharacters(in: .whitespacesAndNewlines),
            hintText: hint,
            explanationText: explanation,
            topicTag: topicTag,
            isAIGenerated: isAIGenerated,
            deviceID: deviceID
        )
        context.insert(card)
        card.deck = deck
        card.deckID = deck.id
        deck.touch(deviceID: deviceID)
        try context.save()
        return card
    }

    public func dueCards(in deck: FlashcardDeck, asOf now: Date = Date()) -> [Flashcard] {
        (deck.flashcards ?? [])
            .filter { !$0.isSoftDeleted && !$0.isSuspended && $0.nextReviewDate <= now }
            .sorted { $0.nextReviewDate < $1.nextReviewDate }
    }

    public func softDelete(_ deck: FlashcardDeck) throws {
        deck.markSoftDeleted(deviceID: deviceID)
        for card in deck.flashcards ?? [] where !card.isSoftDeleted {
            card.markSoftDeleted(deviceID: deviceID)
        }
        try context.save()
    }

    // MARK: - Quizzes

    public func fetchQuizzes() throws -> [Quiz] {
        let descriptor = FetchDescriptor<Quiz>(
            predicate: #Predicate<Quiz> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\Quiz.updatedAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    public func fetchQuiz(by id: UUID) throws -> Quiz? {
        let targetID = id
        let descriptor = FetchDescriptor<Quiz>(
            predicate: #Predicate<Quiz> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        return try context.fetch(descriptor).first
    }

    @discardableResult
    public func createQuiz(
        title: String,
        topicDescription: String = "",
        timeLimitMinutes: Int = 10,
        isAIGenerated: Bool = false,
        subject: Subject? = nil
    ) throws -> Quiz {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            throw NOVAError.validationFailed(field: "Tên bài kiểm tra", message: "Không được để trống.")
        }
        let quiz = Quiz(
            title: cleanTitle,
            topicDescription: topicDescription,
            timeLimitMinutes: timeLimitMinutes,
            isAIGenerated: isAIGenerated,
            deviceID: deviceID
        )
        context.insert(quiz)
        quiz.subject = subject
        quiz.subjectID = subject?.id
        try context.save()
        return quiz
    }

    @discardableResult
    public func addQuestion(
        to quiz: Quiz,
        type: QuizQuestionType,
        prompt: String,
        choices: [String],
        correctAnswer: String,
        explanation: String = ""
    ) throws -> QuizQuestion {
        let existingCount = (quiz.questions ?? []).filter { !$0.isSoftDeleted }.count
        let question = QuizQuestion(
            orderIndex: existingCount,
            questionType: type,
            prompt: prompt,
            choices: choices,
            correctAnswer: correctAnswer,
            explanation: explanation,
            deviceID: deviceID
        )
        context.insert(question)
        question.quiz = quiz
        question.quizID = quiz.id
        quiz.touch(deviceID: deviceID)
        try context.save()
        return question
    }

    // MARK: - Study Tasks, Goals, Schedules & Sessions

    public func fetchTasks() throws -> [StudyTask] {
        let descriptor = FetchDescriptor<StudyTask>(
            predicate: #Predicate<StudyTask> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\StudyTask.updatedAt, order: .reverse)]
        )
        return try context.fetch(descriptor).sorted { lhs, rhs in
            let lDone = lhs.status == .completed
            let rDone = rhs.status == .completed
            if lDone != rDone { return !lDone }
            if lhs.priorityRaw != rhs.priorityRaw { return lhs.priorityRaw > rhs.priorityRaw }
            return (lhs.dueDate ?? .distantFuture) < (rhs.dueDate ?? .distantFuture)
        }
    }

    @discardableResult
    public func createTask(
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        estimatedMinutes: Int = 30,
        priority: StudyTaskPriority = .medium,
        isAIGenerated: Bool = false,
        subject: Subject? = nil,
        schedule: StudySchedule? = nil
    ) throws -> StudyTask {
        let task = StudyTask(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes,
            dueDate: dueDate,
            estimatedMinutes: estimatedMinutes,
            priority: priority,
            deviceID: deviceID
        )
        task.isAIGenerated = isAIGenerated
        context.insert(task)
        task.subject = subject
        task.subjectID = subject?.id
        task.schedule = schedule
        task.scheduleID = schedule?.id
        try context.save()
        return task
    }

    public func toggleTaskCompletion(_ task: StudyTask) throws {
        if task.status == .completed {
            task.status = .todo
            task.completedAt = nil
        } else {
            task.status = .completed
            task.completedAt = Date()
        }
        task.touch(deviceID: deviceID)
        try context.save()
    }

    public func fetchGoals() throws -> [StudyGoal] {
        let descriptor = FetchDescriptor<StudyGoal>(
            predicate: #Predicate<StudyGoal> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\StudyGoal.updatedAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    @discardableResult
    public func createGoal(
        title: String,
        goalType: StudyGoalType = .dailyMinutes,
        targetValue: Double = 60,
        targetDate: Date? = nil,
        subject: Subject? = nil
    ) throws -> StudyGoal {
        let goal = StudyGoal(
            title: title,
            goalType: goalType,
            targetValue: targetValue,
            targetDate: targetDate,
            deviceID: deviceID
        )
        context.insert(goal)
        goal.subject = subject
        goal.subjectID = subject?.id
        try context.save()
        return goal
    }

    public func advanceGoal(_ goal: StudyGoal, by delta: Double) throws {
        goal.currentValue = min(goal.targetValue, max(0, goal.currentValue + delta))
        goal.isCompleted = goal.currentValue >= goal.targetValue
        goal.touch(deviceID: deviceID)
        try context.save()
    }

    @discardableResult
    public func logStudySession(
        kind: StudySessionKind,
        durationSeconds: Int,
        focusNotes: String = "",
        subject: Subject? = nil
    ) throws -> StudySession {
        let now = Date()
        let session = StudySession(
            kind: kind,
            startedAt: now.addingTimeInterval(-Double(durationSeconds)),
            durationSeconds: durationSeconds,
            deviceID: deviceID
        )
        session.endedAt = now
        session.focusNotes = focusNotes
        context.insert(session)
        session.subject = subject
        session.subjectID = subject?.id

        try StudyStatisticsUpdater.recordStudyDuration(
            seconds: durationSeconds,
            deviceID: deviceID,
            in: context,
            at: now
        )
        try context.save()
        return session
    }
}
