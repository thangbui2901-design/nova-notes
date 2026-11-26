import Foundation
import SwiftData
import AppCore
import DataLayer
import AssetManagement

public struct LearningAnalyticsSnapshot: Sendable, Equatable {
    public let currentStreakDays: Int
    public let totalStudyMinutes7Days: Int
    public let totalFlashcardsReviewed: Int
    public let flashcardRetentionPercent: Double
    public let quizzesCompleted: Int
    public let averageQuizScore: Double
    public let totalNotesCount: Int
    public let totalPDFCount: Int
    public let totalSummariesCount: Int
    public let totalStorageBytes: Int64
}

/// Computes local learning progress, retention, streak, and storage analytics from SwiftData & AssetStorageService.
@MainActor
public final class LearningAnalyticsService {
    private let context: ModelContext
    private let storage: AssetStorageService

    public init(context: ModelContext, storage: AssetStorageService = AssetStorageService()) {
        self.context = context
        self.storage = storage
    }

    public func computeSnapshot() throws -> LearningAnalyticsSnapshot {
        let stats = try context.fetch(
            FetchDescriptor<StudyStatistics>(
                predicate: #Predicate<StudyStatistics> { $0.isSoftDeleted == false },
                sortBy: [SortDescriptor(\StudyStatistics.dayKey, order: .reverse)]
            )
        )

        let totalSeconds = stats.prefix(7).reduce(0) { $0 + $1.totalStudySeconds }
        let totalCards = stats.reduce(0) { $0 + $1.flashcardsReviewed }
        let totalCorrect = stats.reduce(0) { $0 + $1.flashcardsCorrect }
        let retention = totalCards > 0 ? (Double(totalCorrect) / Double(totalCards)) * 100.0 : 0.0
        let totalQuizzes = stats.reduce(0) { $0 + $1.quizzesCompleted }
        let avgQuiz = stats.filter { $0.quizzesCompleted > 0 }.isEmpty
            ? 0.0
            : stats.filter { $0.quizzesCompleted > 0 }.map(\.averageQuizScore).reduce(0, +) / Double(stats.filter { $0.quizzesCompleted > 0 }.count)

        let notesCount = try context.fetch(FetchDescriptor<NotePage>(predicate: #Predicate<NotePage> { $0.isSoftDeleted == false })).count
        let pdfCount = try context.fetch(FetchDescriptor<DataLayer.PDFDocument>(predicate: #Predicate<DataLayer.PDFDocument> { $0.isSoftDeleted == false })).count
        let summaryCount = try context.fetch(FetchDescriptor<AISummary>(predicate: #Predicate<AISummary> { $0.isSoftDeleted == false })).count

        let activeDays = Set(stats.filter { $0.totalStudySeconds > 0 || $0.flashcardsReviewed > 0 || $0.quizzesCompleted > 0 }.map(\.dayKey))
        let streak = computeStreak(activeDayKeys: activeDays)

        return LearningAnalyticsSnapshot(
            currentStreakDays: streak,
            totalStudyMinutes7Days: totalSeconds / 60,
            totalFlashcardsReviewed: totalCards,
            flashcardRetentionPercent: retention,
            quizzesCompleted: totalQuizzes,
            averageQuizScore: avgQuiz,
            totalNotesCount: notesCount,
            totalPDFCount: pdfCount,
            totalSummariesCount: summaryCount,
            totalStorageBytes: storage.totalStorageBytes()
        )
    }

    private func computeStreak(activeDayKeys: Set<String>) -> Int {
        guard !activeDayKeys.isEmpty else { return 0 }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        var streak = 0
        var cursor = Date()
        for _ in 0..<365 {
            let key = formatter.string(from: cursor)
            if activeDayKeys.contains(key) {
                streak += 1
                guard let prev = Calendar.current.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            } else if streak == 0 {
                // Allow streak to still count from yesterday if user hasn't studied yet today
                guard let prev = Calendar.current.date(byAdding: .day, value: -1, to: cursor) else { break }
                let yKey = formatter.string(from: prev)
                if activeDayKeys.contains(yKey) {
                    cursor = prev
                } else {
                    break
                }
            } else {
                break
            }
        }
        return streak
    }
}
