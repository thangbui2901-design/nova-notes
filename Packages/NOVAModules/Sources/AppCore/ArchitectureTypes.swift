import Foundation

/// Common metadata contract enforced across NOVA Notes persisted entities.
public protocol NOVAModelMetadata: AnyObject {
    var id: UUID { get set }
    var createdAt: Date { get set }
    var updatedAt: Date { get set }
    var isSoftDeleted: Bool { get set }
    var deletedAt: Date? { get set }
    var syncVersion: Int { get set }
    var lastModifiedDeviceID: String { get set }
}

public extension NOVAModelMetadata {
    /// Marks a record as modified, advancing its monotonic sync version and timestamp.
    func touch(deviceID: String, at date: Date = Date()) {
        self.updatedAt = date
        self.syncVersion += 1
        self.lastModifiedDeviceID = deviceID
    }

    /// Soft-deletes a record so CloudKit sync propagates tombstones safely without data races.
    func markSoftDeleted(deviceID: String, at date: Date = Date()) {
        self.isSoftDeleted = true
        self.deletedAt = date
        touch(deviceID: deviceID, at: date)
    }

    /// Restores a previously soft-deleted record.
    func restoreFromSoftDelete(deviceID: String, at date: Date = Date()) {
        self.isSoftDeleted = false
        self.deletedAt = nil
        touch(deviceID: deviceID, at: date)
    }
}

/// Hex color validation & sanitization utility for persisted subject/notebook accents.
public enum HexColorValidator: Sendable {
    public static func normalizedHex(_ raw: String, fallback: String = "#2563EB") -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let stripped = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard stripped.count == 6, stripped.allSatisfy({ $0.isHexDigit }) else {
            return fallback
        }
        return "#\(stripped)"
    }
}
