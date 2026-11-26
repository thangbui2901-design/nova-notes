import Foundation

/// Unified domain error taxonomy for NOVA Notes.
public enum NOVAError: Error, LocalizedError, Sendable, Equatable {
    case persistenceInitializationFailed(reason: String)
    case recordNotFound(entity: String, id: UUID)
    case validationFailed(field: String, message: String)
    case syncUnavailable(reason: String)
    case syncConflictDetected(entity: String, id: UUID)
    case assetIntegrityMismatch(expectedSHA256: String, actualSHA256: String)
    case assetNotFound(relativePath: String)
    case aiUnavailable(reason: String)
    case aiExternalConsentRequired
    case aiProviderNotConfigured
    case operationCancelled

    public var errorDescription: String? {
        switch self {
        case .persistenceInitializationFailed(let reason):
            return "Unable to initialize local learning database: \(reason)"
        case .recordNotFound(let entity, let id):
            return "\(entity) with identifier \(id.uuidString) could not be found."
        case .validationFailed(let field, let message):
            return "Invalid \(field): \(message)"
        case .syncUnavailable(let reason):
            return "iCloud synchronization is currently unavailable: \(reason)"
        case .syncConflictDetected(let entity, let id):
            return "A synchronization conflict was detected for \(entity) (\(id.uuidString))."
        case .assetIntegrityMismatch(let expected, let actual):
            return "Asset integrity check failed (expected \(expected.prefix(12)), got \(actual.prefix(12)))."
        case .assetNotFound(let relativePath):
            return "Local file asset could not be located at '\(relativePath)'."
        case .aiUnavailable(let reason):
            return "NOVA AI is currently unavailable: \(reason)"
        case .aiExternalConsentRequired:
            return "Explicit permission is required before sending any personal study material to an external AI provider."
        case .aiProviderNotConfigured:
            return "No external AI provider credentials are configured. On-device AI will be used when supported."
        case .operationCancelled:
            return "The operation was cancelled."
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .persistenceInitializationFailed:
            return "Restart NOVA Notes. Your local data remains preserved on disk."
        case .syncUnavailable:
            return "You can continue working fully offline. Changes will sync automatically once iCloud and network access are restored."
        case .aiExternalConsentRequired:
            return "Review Privacy & AI settings to grant explicit consent or switch to on-device AI."
        case .aiProviderNotConfigured:
            return "Configure an external provider in Settings or use Apple on-device Foundation Models."
        default:
            return nil
        }
    }
}
