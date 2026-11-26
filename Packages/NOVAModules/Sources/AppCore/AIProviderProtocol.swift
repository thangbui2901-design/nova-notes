import Foundation

/// Execution boundary for AI providers so private study data never leaves the device unintentionally.
public enum AIProviderKind: String, Codable, Sendable, CaseIterable {
    case onDeviceFoundationModels
    case externalCloudProvider

    public var isLocalOnly: Bool {
        self == .onDeviceFoundationModels
    }

    public var displayName: String {
        switch self {
        case .onDeviceFoundationModels: return "On-Device (Foundation Models)"
        case .externalCloudProvider: return "External Provider (Opt-in)"
        }
    }
}

/// Explicit privacy consent configuration checked before any external AI request.
public struct AIConsentPolicy: Codable, Sendable, Equatable {
    public var allowExternalCloudAI: Bool
    public var allowedExternalProviderName: String?
    public var consentedAt: Date?
    public var requirePerRequestConfirmationForPDFs: Bool

    public init(
        allowExternalCloudAI: Bool = false,
        allowedExternalProviderName: String? = nil,
        consentedAt: Date? = nil,
        requirePerRequestConfirmationForPDFs: Bool = true
    ) {
        self.allowExternalCloudAI = allowExternalCloudAI
        self.allowedExternalProviderName = allowedExternalProviderName
        self.consentedAt = consentedAt
        self.requirePerRequestConfirmationForPDFs = requirePerRequestConfirmationForPDFs
    }

    /// Validates whether a request may execute on the given provider kind.
    public func validateExecution(for kind: AIProviderKind) throws {
        if kind.isLocalOnly {
            return
        }
        guard allowExternalCloudAI, consentedAt != nil else {
            throw NOVAError.aiExternalConsentRequired
        }
    }
}

/// Grounded reference back to an original personal note or PDF page.
public struct AISourceCitation: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let sourceEntityType: String
    public let sourceEntityID: UUID
    public let sourceTitle: String
    public let pageNumber: Int?
    public let excerpt: String

    public init(
        id: UUID = UUID(),
        sourceEntityType: String,
        sourceEntityID: UUID,
        sourceTitle: String,
        pageNumber: Int? = nil,
        excerpt: String
    ) {
        self.id = id
        self.sourceEntityType = sourceEntityType
        self.sourceEntityID = sourceEntityID
        self.sourceTitle = sourceTitle
        self.pageNumber = pageNumber
        self.excerpt = excerpt
    }
}

public struct AIGenerationRequest: Sendable, Equatable {
    public let taskIdentifier: String
    public let systemInstruction: String
    public let prompt: String
    public let groundedSources: [AISourceCitation]
    public let preferredLanguageCode: String

    public init(
        taskIdentifier: String,
        systemInstruction: String,
        prompt: String,
        groundedSources: [AISourceCitation] = [],
        preferredLanguageCode: String = "en"
    ) {
        self.taskIdentifier = taskIdentifier
        self.systemInstruction = systemInstruction
        self.prompt = prompt
        self.groundedSources = groundedSources
        self.preferredLanguageCode = preferredLanguageCode
    }
}

public struct AIGenerationResponse: Sendable, Equatable {
    public let text: String
    public let providerKind: AIProviderKind
    public let modelIdentifier: String
    public let citations: [AISourceCitation]
    public let generatedAt: Date

    public init(
        text: String,
        providerKind: AIProviderKind,
        modelIdentifier: String,
        citations: [AISourceCitation] = [],
        generatedAt: Date = Date()
    ) {
        self.text = text
        self.providerKind = providerKind
        self.modelIdentifier = modelIdentifier
        self.citations = citations
        self.generatedAt = generatedAt
    }
}

/// Core abstraction implemented in Phase 5 by FoundationModelsProvider and optional external providers.
public protocol AIProvider: Sendable {
    var kind: AIProviderKind { get }
    var modelIdentifier: String { get }
    func isAvailable() async -> Bool
    func generate(request: AIGenerationRequest, consentPolicy: AIConsentPolicy) async throws -> AIGenerationResponse
}
