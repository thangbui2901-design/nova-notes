import Foundation
import CryptoKit
import AppCore
import DataLayer

/// Local file storage manager for large binary study assets (PDFs, PencilKit drawings, audio, images, backups)
/// with SHA-256 checksum computation and integrity verification.
public final class AssetStorageService: Sendable {
    public let baseDirectoryURL: URL

    public enum Subfolder: String, CaseIterable, Sendable {
        case pdfs
        case drawings
        case audio
        case images
        case backups
        case attachments
    }

    public init(baseDirectoryURL: URL? = nil) {
        if let baseDirectoryURL {
            self.baseDirectoryURL = baseDirectoryURL
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.baseDirectoryURL = docs.appendingPathComponent("NOVAAssets", isDirectory: true)
        }
    }

    public func ensureDirectoriesExist() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: baseDirectoryURL.path) {
            try fm.createDirectory(at: baseDirectoryURL, withIntermediateDirectories: true)
        }
        for folder in Subfolder.allCases {
            let url = baseDirectoryURL.appendingPathComponent(folder.rawValue, isDirectory: true)
            if !fm.fileExists(atPath: url.path) {
                try fm.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }

    public struct StoredAssetReceipt: Sendable, Equatable {
        public let relativePath: String
        public let fileSizeBytes: Int64
        public let checksumSHA256: String
    }

    public func saveData(
        _ data: Data,
        fileName: String,
        in subfolder: Subfolder
    ) throws -> StoredAssetReceipt {
        try ensureDirectoriesExist()
        let sanitized = fileName.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "..", with: "_")
        let uniqueName = "\(UUID().uuidString.prefix(8))_\(sanitized)"
        let relativePath = "\(subfolder.rawValue)/\(uniqueName)"
        let destURL = resolveURL(for: relativePath)
        try data.write(to: destURL, options: [.atomic])
        return StoredAssetReceipt(
            relativePath: relativePath,
            fileSizeBytes: Int64(data.count),
            checksumSHA256: Self.sha256Hex(of: data)
        )
    }

    public func overwriteData(_ data: Data, atRelativePath relativePath: String) throws -> StoredAssetReceipt {
        try ensureDirectoriesExist()
        let destURL = resolveURL(for: relativePath)
        try data.write(to: destURL, options: [.atomic])
        return StoredAssetReceipt(
            relativePath: relativePath,
            fileSizeBytes: Int64(data.count),
            checksumSHA256: Self.sha256Hex(of: data)
        )
    }

    public func copyFile(from sourceURL: URL, preferredFileName: String? = nil, in subfolder: Subfolder) throws -> StoredAssetReceipt {
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: sourceURL)
        let name = preferredFileName ?? sourceURL.lastPathComponent
        return try saveData(data, fileName: name, in: subfolder)
    }

    public func readData(atRelativePath relativePath: String) throws -> Data {
        let url = resolveURL(for: relativePath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw NOVAError.assetNotFound(relativePath: relativePath)
        }
        return try Data(contentsOf: url)
    }

    public func verifyIntegrity(atRelativePath relativePath: String, expectedSHA256: String) throws {
        let data = try readData(atRelativePath: relativePath)
        let actual = Self.sha256Hex(of: data)
        guard actual.lowercased() == expectedSHA256.lowercased() else {
            throw NOVAError.assetIntegrityMismatch(expectedSHA256: expectedSHA256, actualSHA256: actual)
        }
    }

    public func deleteAsset(atRelativePath relativePath: String) throws {
        let url = resolveURL(for: relativePath)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    public func resolveURL(for relativePath: String) -> URL {
        baseDirectoryURL.appendingPathComponent(relativePath, isDirectory: false)
    }

    public func totalStorageBytes() -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: baseDirectoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
               values.isRegularFile == true,
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    public static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
