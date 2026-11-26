import Foundation
import SwiftData
import AppCore

/// Actionable study task or revision assignment with deadline and priority.
@Model
public final class StudyTask: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var notes: String = ""
    public var dueDate: Date? = nil
    public var estimatedMinutes: Int = 30
    public var priorityRaw: Int = StudyTaskPriority.medium.rawValue
    public var statusRaw: String = StudyTaskStatus.todo.rawValue
    public var completedAt: Date? = nil
    public var isAIGenerated: Bool = false

    public var subjectID: UUID? = nil
    public var goalID: UUID? = nil
    public var scheduleID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil
    public var goal: StudyGoal? = nil
    public var schedule: StudySchedule? = nil

    public var priority: StudyTaskPriority {
        get { StudyTaskPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    public var status: StudyTaskStatus {
        get { StudyTaskStatus(rawValue: statusRaw) ?? .todo }
        set { statusRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        estimatedMinutes: Int = 30,
        priority: StudyTaskPriority = .medium,
        subject: Subject? = nil,
        goal: StudyGoal? = nil,
        schedule: StudySchedule? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.estimatedMinutes = estimatedMinutes
        self.priorityRaw = priority.rawValue
        self.subject = subject
        self.subjectID = subject?.id
        self.goal = goal
        self.goalID = goal?.id
        self.schedule = schedule
        self.scheduleID = schedule?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Measurable learning target (daily study minutes, mastery threshold, or exam prep milestone).
@Model
public final class StudyGoal: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var goalTypeRaw: String = StudyGoalType.dailyMinutes.rawValue
    public var targetValue: Double = 60
    public var currentValue: Double = 0
    public var targetDate: Date? = nil
    public var isCompleted: Bool = false

    public var subjectID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var subject: Subject? = nil

    @Relationship(deleteRule: .nullify, inverse: \StudyTask.goal)
    public var tasks: [StudyTask]? = []

    public var goalType: StudyGoalType {
        get { StudyGoalType(rawValue: goalTypeRaw) ?? .dailyMinutes }
        set { goalTypeRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        title: String,
        goalType: StudyGoalType = .dailyMinutes,
        targetValue: Double = 60,
        targetDate: Date? = nil,
        subject: Subject? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.goalTypeRaw = goalType.rawValue
        self.targetValue = targetValue
        self.targetDate = targetDate
        self.subject = subject
        self.subjectID = subject?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Structured multi-day revision or semester study plan.
@Model
public final class StudySchedule: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var startDate: Date = Date()
    public var endDate: Date = Date()
    public var weeklyTargetMinutes: Int = 300
    public var isActive: Bool = true
    public var isAIGenerated: Bool = false

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \StudyTask.schedule)
    public var tasks: [StudyTask]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        startDate: Date = Date(),
        endDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date(),
        weeklyTargetMinutes: Int = 300,
        isAIGenerated: Bool = false,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.weeklyTargetMinutes = weeklyTargetMinutes
        self.isAIGenerated = isAIGenerated
        self.lastModifiedDeviceID = deviceID
    }
}

/// Daily aggregated study metrics for fast Dashboard & Analytics queries.
@Model
public final class StudyStatistics: NOVAModelMetadata {
    public var id: UUID = UUID()
    /// ISO-8601 calendar day string e.g. "2026-11-26" (non-unique for CloudKit compatibility; deduplicated by service).
    public var dayKey: String = ""
    public var totalStudySeconds: Int = 0
    public var flashcardsReviewed: Int = 0
    public var flashcardsCorrect: Int = 0
    public var quizzesCompleted: Int = 0
    public var averageQuizScore: Double = 0
    public var notesEditedCount: Int = 0
    public var currentStreakDays: Int = 0

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public init(
        id: UUID = UUID(),
        dayKey: String,
        totalStudySeconds: Int = 0,
        deviceID: String = ""
    ) {
        self.id = id
        self.dayKey = dayKey
        self.totalStudySeconds = totalStudySeconds
        self.lastModifiedDeviceID = deviceID
    }
}
