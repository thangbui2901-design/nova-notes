import Foundation
import OSLog

/// Structured OSLog categories for NOVA Notes.
/// Always avoid logging raw private note contents, PDF text, or API credentials.
public enum LogCategory: String, Sendable, CaseIterable {
    case app
    case persistence
    case sync
    case assets
    case ai
    case notes
    case drawing
    case pdf
    case study
    case search
    case audio
    case security
}

public struct AppLogger: Sendable {
    private let category: LogCategory

    public init(category: LogCategory) {
        self.category = category
    }

    private var logger: Logger {
        Logger(subsystem: AppEnvironment.appSubsystem, category: category.rawValue)
    }

    public func debug(_ message: String) {
        logger.debug("\(message, privacy: .public)")
    }

    public func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    public func notice(_ message: String) {
        logger.notice("\(message, privacy: .public)")
    }

    public func warning(_ message: String) {
        logger.warning("\(message, privacy: .public)")
    }

    public func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }

    public func fault(_ message: String) {
        logger.fault("\(message, privacy: .public)")
    }
}
