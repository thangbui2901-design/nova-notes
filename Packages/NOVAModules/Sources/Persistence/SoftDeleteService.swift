import Foundation
import SwiftData
import AppCore
import DataLayer

/// Handles CloudKit-safe soft deletion, restoration, and delayed tombstone cleanup.
public enum SoftDeleteService {
    @MainActor
    public static func softDelete(
        subject: Subject,
        cascadeToChildren: Bool = true,
        deviceID: String,
        in context: ModelContext
    ) throws {
        let now = Date()
        subject.markSoftDeleted(deviceID: deviceID, at: now)

        if cascadeToChildren {
            for notebook in subject.notebooks ?? [] where !notebook.isSoftDeleted {
                try softDelete(notebook: notebook, cascadeToChildren: true, deviceID: deviceID, in: context, saveImmediately: false)
            }
            for pdf in subject.pdfDocuments ?? [] where !pdf.isSoftDeleted {
                pdf.markSoftDeleted(deviceID: deviceID, at: now)
            }
            for deck in subject.flashcardDecks ?? [] where !deck.isSoftDeleted {
                deck.markSoftDeleted(deviceID: deviceID, at: now)
                for card in deck.flashcards ?? [] where !card.isSoftDeleted {
                    card.markSoftDeleted(deviceID: deviceID, at: now)
                }
            }
            for quiz in subject.quizzes ?? [] where !quiz.isSoftDeleted {
                quiz.markSoftDeleted(deviceID: deviceID, at: now)
            }
        }
        try context.save()
    }

    @MainActor
    public static func softDelete(
        notebook: Notebook,
        cascadeToChildren: Bool = true,
        deviceID: String,
        in context: ModelContext,
        saveImmediately: Bool = true
    ) throws {
        let now = Date()
        notebook.markSoftDeleted(deviceID: deviceID, at: now)

        if cascadeToChildren {
            for section in notebook.sections ?? [] where !section.isSoftDeleted {
                section.markSoftDeleted(deviceID: deviceID, at: now)
            }
            for page in notebook.notePages ?? [] where !page.isSoftDeleted {
                page.markSoftDeleted(deviceID: deviceID, at: now)
            }
        }

        if saveImmediately {
            try context.save()
        }
    }

    @MainActor
    public static func restore(
        subject: Subject,
        restoreChildren: Bool = true,
        deviceID: String,
        in context: ModelContext
    ) throws {
        let now = Date()
        subject.restoreFromSoftDelete(deviceID: deviceID, at: now)
        if restoreChildren {
            for notebook in subject.notebooks ?? [] where notebook.isSoftDeleted {
                notebook.restoreFromSoftDelete(deviceID: deviceID, at: now)
                for section in notebook.sections ?? [] where section.isSoftDeleted {
                    section.restoreFromSoftDelete(deviceID: deviceID, at: now)
                }
                for page in notebook.notePages ?? [] where page.isSoftDeleted {
                    page.restoreFromSoftDelete(deviceID: deviceID, at: now)
                }
            }
        }
        try context.save()
    }

    /// Permanently removes expired soft-deleted Subject tombstones older than `retentionDays`.
    @MainActor
    @discardableResult
    public static func purgeExpiredTombstones(
        olderThanDays retentionDays: Int = 30,
        referenceDate: Date = Date(),
        in context: ModelContext
    ) throws -> Int {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: referenceDate) else {
            return 0
        }

        let descriptor = FetchDescriptor<Subject>(
            predicate: #Predicate<Subject> { $0.isSoftDeleted == true }
        )
        let deletedSubjects = try context.fetch(descriptor)
        var purgedCount = 0

        for subject in deletedSubjects {
            if let deletedAt = subject.deletedAt, deletedAt < cutoff {
                context.delete(subject)
                purgedCount += 1
            }
        }

        if purgedCount > 0 {
            try context.save()
        }
        return purgedCount
    }
}
