import Foundation
import SwiftData
import AppCore
import DataLayer

public struct SM2ScheduleResult: Sendable, Equatable {
    public let easeFactor: Double
    public let intervalDays: Int
    public let repetitions: Int
    public let lapses: Int
    public let nextReviewDate: Date

    public init(easeFactor: Double, intervalDays: Int, repetitions: Int, lapses: Int, nextReviewDate: Date) {
        self.easeFactor = easeFactor
        self.intervalDays = intervalDays
        self.repetitions = repetitions
        self.lapses = lapses
        self.nextReviewDate = nextReviewDate
    }
}

/// Pure SM-2 spaced repetition algorithm & SwiftData review logger.
public enum SpacedRepetitionEngine: Sendable {
    public static let minimumEaseFactor: Double = 1.3

    public static func calculateNextSchedule(
        easeFactor: Double,
        intervalDays: Int,
        repetitions: Int,
        lapses: Int,
        rating: FlashcardRating,
        now: Date = Date()
    ) -> SM2ScheduleResult {
        // Map 1..4 rating onto SM-2 quality 1..5
        let quality: Double
        switch rating {
        case .again: quality = 1.0
        case .hard: quality = 3.0
        case .good: quality = 4.0
        case .easy: quality = 5.0
        }

        let delta = 0.1 - (5.0 - quality) * (0.08 + (5.0 - quality) * 0.02)
        let updatedEase = max(minimumEaseFactor, easeFactor + delta)

        let nextReps: Int
        let nextInterval: Int
        let nextLapses: Int

        if rating == .again {
            nextReps = 0
            nextInterval = 1
            nextLapses = lapses + 1
        } else {
            nextLapses = lapses
            nextReps = repetitions + 1
            switch nextReps {
            case 1:
                nextInterval = rating == .easy ? 3 : 1
            case 2:
                nextInterval = rating == .hard ? 3 : (rating == .easy ? 7 : 6)
            default:
                let multiplier: Double
                switch rating {
                case .hard: multiplier = max(1.2, updatedEase * 0.8)
                case .good: multiplier = updatedEase
                case .easy: multiplier = updatedEase * 1.3
                case .again: multiplier = 1.0
                }
                nextInterval = max(1, Int(round(Double(max(1, intervalDays)) * multiplier)))
            }
        }

        let nextDate = Calendar.current.date(byAdding: .day, value: nextInterval, to: now) ?? now
        return SM2ScheduleResult(
            easeFactor: updatedEase,
            intervalDays: nextInterval,
            repetitions: nextReps,
            lapses: nextLapses,
            nextReviewDate: nextDate
        )
    }

    @MainActor
    @discardableResult
    public static func recordReview(
        for card: Flashcard,
        rating: FlashcardRating,
        responseTimeSeconds: Double = 0,
        deviceID: String,
        in context: ModelContext,
        now: Date = Date()
    ) throws -> ReviewProgress {
        let prevInterval = card.intervalDays
        let result = calculateNextSchedule(
            easeFactor: card.easeFactor,
            intervalDays: card.intervalDays,
            repetitions: card.repetitions,
            lapses: card.lapses,
            rating: rating,
            now: now
        )

        card.easeFactor = result.easeFactor
        card.intervalDays = result.intervalDays
        card.repetitions = result.repetitions
        card.lapses = result.lapses
        card.nextReviewDate = result.nextReviewDate
        card.lastReviewedAt = now
        card.touch(deviceID: deviceID, at: now)

        let log = ReviewProgress(
            rating: rating,
            responseTimeSeconds: responseTimeSeconds,
            previousIntervalDays: prevInterval,
            newIntervalDays: result.intervalDays,
            newEaseFactor: result.easeFactor,
            deviceID: deviceID
        )
        log.reviewedAt = now
        context.insert(log)
        log.flashcard = card
        log.flashcardID = card.id

        try StudyStatisticsUpdater.recordFlashcardReview(
            wasCorrect: rating != .again,
            deviceID: deviceID,
            in: context,
            at: now
        )

        try context.save()
        return log
    }
}
