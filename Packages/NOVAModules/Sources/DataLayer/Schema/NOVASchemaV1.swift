import Foundation
import SwiftData

/// Version 1 of the CloudKit-compatible NOVA Notes SwiftData schema containing all 32 domain models.
public enum NOVASchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            // Learning (6)
            Subject.self,
            Notebook.self,
            Section.self,
            NotePage.self,
            Tag.self,
            NoteTag.self,
            // Documents (5)
            DrawingDocument.self,
            PDFDocument.self,
            PDFAnnotation.self,
            MediaAsset.self,
            PaperTemplate.self,
            // Study (7)
            FlashcardDeck.self,
            Flashcard.self,
            ReviewProgress.self,
            Quiz.self,
            QuizQuestion.self,
            QuizAttempt.self,
            StudySession.self,
            // Planner (4)
            StudyTask.self,
            StudyGoal.self,
            StudySchedule.self,
            StudyStatistics.self,
            // AI (6)
            AIConversation.self,
            AIMessage.self,
            AISummary.self,
            AIStudyMaterial.self,
            AIJob.self,
            AISourceReference.self,
            // Sync (4)
            SyncMetadata.self,
            BackupRecord.self,
            AppSettings.self,
            UserPreference.self
        ]
    }
}
