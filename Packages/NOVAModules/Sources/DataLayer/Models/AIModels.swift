import Foundation
import SwiftData
import AppCore

/// Persistent NOVA AI tutor or study conversation thread.
@Model
public final class AIConversation: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = "New Study Conversation"
    public var contextSummary: String = ""
    public var preferredLanguageCode: String = "en"
    public var providerKindRaw: String = AIProviderKind.onDeviceFoundationModels.rawValue
    public var linkedSubjectID: UUID? = nil
    public var linkedNotebookID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \AIMessage.conversation)
    public var messages: [AIMessage]? = []

    @Relationship(deleteRule: .nullify, inverse: \AISourceReference.conversation)
    public var sourceReferences: [AISourceReference]? = []

    public init(
        id: UUID = UUID(),
        title: String = "New Study Conversation",
        preferredLanguageCode: String = "en",
        linkedSubjectID: UUID? = nil,
        linkedNotebookID: UUID? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.preferredLanguageCode = preferredLanguageCode
        self.linkedSubjectID = linkedSubjectID
        self.linkedNotebookID = linkedNotebookID
        self.lastModifiedDeviceID = deviceID
    }
}

/// Individual turn inside an AIConversation, clearly marked with provenance and model metadata.
@Model
public final class AIMessage: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var roleRaw: String = AIMessageRole.user.rawValue
    public var content: String = ""
    public var orderIndex: Int = 0
    public var isAIGenerated: Bool = false
    public var modelIdentifier: String = ""
    public var providerKindRaw: String = AIProviderKind.onDeviceFoundationModels.rawValue

    public var conversationID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var conversation: AIConversation? = nil

    @Relationship(deleteRule: .nullify, inverse: \AISourceReference.message)
    public var sourceReferences: [AISourceReference]? = []

    public var role: AIMessageRole {
        get { AIMessageRole(rawValue: roleRaw) ?? .user }
        set { roleRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        role: AIMessageRole,
        content: String,
        orderIndex: Int = 0,
        modelIdentifier: String = "",
        conversation: AIConversation? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.roleRaw = role.rawValue
        self.content = content
        self.orderIndex = orderIndex
        self.isAIGenerated = (role == .assistant)
        self.modelIdentifier = modelIdentifier
        self.conversation = conversation
        self.conversationID = conversation?.id
        self.lastModifiedDeviceID = deviceID
    }
}

/// Source-grounded AI summary of a PDF, notebook, or chapter, editable by the user.
@Model
public final class AISummary: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var title: String = ""
    public var summaryMarkdown: String = ""
    public var keyConceptsJSON: String = "[]"
    public var sourceEntityType: String = ""
    public var sourceEntityID: UUID? = nil
    public var modelIdentifier: String = ""
    public var isUserEdited: Bool = false

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \AISourceReference.summary)
    public var sourceReferences: [AISourceReference]? = []

    public init(
        id: UUID = UUID(),
        title: String,
        summaryMarkdown: String,
        sourceEntityType: String = "",
        sourceEntityID: UUID? = nil,
        modelIdentifier: String = "",
        deviceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.summaryMarkdown = summaryMarkdown
        self.sourceEntityType = sourceEntityType
        self.sourceEntityID = sourceEntityID
        self.modelIdentifier = modelIdentifier
        self.lastModifiedDeviceID = deviceID
    }
}

/// Structured AI-generated learning artifact (mind maps, revision notes, draft cards/quizzes).
@Model
public final class AIStudyMaterial: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var kindRaw: String = AIStudyMaterialKind.revisionNotes.rawValue
    public var title: String = ""
    public var payloadText: String = ""
    public var structuredPayloadJSON: String = "{}"
    public var modelIdentifier: String = ""
    public var isApprovedByUser: Bool = false
    public var linkedSubjectID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    @Relationship(deleteRule: .nullify, inverse: \AISourceReference.studyMaterial)
    public var sourceReferences: [AISourceReference]? = []

    public var kind: AIStudyMaterialKind {
        get { AIStudyMaterialKind(rawValue: kindRaw) ?? .revisionNotes }
        set { kindRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        kind: AIStudyMaterialKind,
        title: String,
        payloadText: String = "",
        structuredPayloadJSON: String = "{}",
        modelIdentifier: String = "",
        linkedSubjectID: UUID? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.title = title
        self.payloadText = payloadText
        self.structuredPayloadJSON = structuredPayloadJSON
        self.modelIdentifier = modelIdentifier
        self.linkedSubjectID = linkedSubjectID
        self.lastModifiedDeviceID = deviceID
    }
}

/// Asynchronous AI generation job tracking progress, retries, and error diagnostics.
@Model
public final class AIJob: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var taskType: String = ""
    public var statusRaw: String = AIJobStatus.queued.rawValue
    public var progressFraction: Double = 0.0
    public var providerKindRaw: String = AIProviderKind.onDeviceFoundationModels.rawValue
    public var targetEntityID: UUID? = nil
    public var resultEntityID: UUID? = nil
    public var errorMessage: String? = nil
    public var startedAt: Date? = nil
    public var finishedAt: Date? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var status: AIJobStatus {
        get { AIJobStatus(rawValue: statusRaw) ?? .queued }
        set { statusRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        taskType: String,
        targetEntityID: UUID? = nil,
        deviceID: String = ""
    ) {
        self.id = id
        self.taskType = taskType
        self.targetEntityID = targetEntityID
        self.lastModifiedDeviceID = deviceID
    }
}

/// Explicit, non-fabricated citation anchoring AI output back to an original note or PDF page.
@Model
public final class AISourceReference: NOVAModelMetadata {
    public var id: UUID = UUID()
    public var sourceEntityType: String = ""
    public var sourceEntityID: UUID = UUID()
    public var sourceTitle: String = ""
    public var pageNumber: Int? = nil
    public var excerpt: String = ""

    public var conversationID: UUID? = nil
    public var messageID: UUID? = nil
    public var summaryID: UUID? = nil
    public var studyMaterialID: UUID? = nil

    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSoftDeleted: Bool = false
    public var deletedAt: Date? = nil
    public var syncVersion: Int = 1
    public var lastModifiedDeviceID: String = ""

    public var conversation: AIConversation? = nil
    public var message: AIMessage? = nil
    public var summary: AISummary? = nil
    public var studyMaterial: AIStudyMaterial? = nil

    public init(
        id: UUID = UUID(),
        sourceEntityType: String,
        sourceEntityID: UUID,
        sourceTitle: String,
        pageNumber: Int? = nil,
        excerpt: String,
        deviceID: String = ""
    ) {
        self.id = id
        self.sourceEntityType = sourceEntityType
        self.sourceEntityID = sourceEntityID
        self.sourceTitle = sourceTitle
        self.pageNumber = pageNumber
        self.excerpt = excerpt
        self.lastModifiedDeviceID = deviceID
    }
}
