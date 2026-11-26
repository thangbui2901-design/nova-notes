import Foundation

public enum PaperStyleType: String, Codable, Sendable, CaseIterable {
    case blank
    case ruled
    case grid
    case dotted
    case cornell
}

public enum PageOrientationType: String, Codable, Sendable, CaseIterable {
    case portrait
    case landscape
}

public enum PDFAnnotationKind: String, Codable, Sendable, CaseIterable {
    case highlight
    case underline
    case strikethrough
    case freehandInk
    case stickyNote
    case bookmark
    case textBox
}

public enum MediaAssetKind: String, Codable, Sendable, CaseIterable {
    case pdf
    case pencilDrawing
    case image
    case audioRecording
    case attachment
}

public enum AssetSyncUploadState: String, Codable, Sendable, CaseIterable {
    case localOnly
    case pendingUpload
    case uploading
    case synced
    case pendingDownload
    case downloading
    case failed
    case conflict
}

public enum FlashcardRating: Int, Codable, Sendable, CaseIterable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4
}

public enum QuizQuestionType: String, Codable, Sendable, CaseIterable {
    case multipleChoice
    case trueFalse
    case fillInTheBlank
    case shortAnswer
}

public enum StudySessionKind: String, Codable, Sendable, CaseIterable {
    case pomodoroFocus
    case reading
    case noteTaking
    case flashcardReview
    case quizPractice
    case aiTutoring
}

public enum StudyTaskPriority: Int, Codable, Sendable, CaseIterable {
    case low = 1
    case medium = 2
    case high = 3
    case urgent = 4
}

public enum StudyTaskStatus: String, Codable, Sendable, CaseIterable {
    case todo
    case inProgress
    case completed
    case deferred
}

public enum StudyGoalType: String, Codable, Sendable, CaseIterable {
    case dailyMinutes
    case weeklyMinutes
    case cardsReviewed
    case quizMastery
    case examPreparation
}

public enum AIMessageRole: String, Codable, Sendable, CaseIterable {
    case system
    case user
    case assistant
}

public enum AIStudyMaterialKind: String, Codable, Sendable, CaseIterable {
    case revisionNotes
    case keyConcepts
    case mindMapJSON
    case flashcardDrafts
    case quizDrafts
    case studyPlanDraft
    case rewrittenNotes
}

public enum AIJobStatus: String, Codable, Sendable, CaseIterable {
    case queued
    case running
    case completed
    case failed
    case cancelled
}

public enum BackupFormatKind: String, Codable, Sendable, CaseIterable {
    case localArchive
    case iCloudSnapshot
    case jsonExport
}
