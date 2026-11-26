import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Runtime environment metadata and hardware/OS capability flags for NOVA Notes.
public struct AppEnvironment: Sendable, Equatable {
    public static let cloudKitContainerIdentifier = "iCloud.com.personal.novanotes"
    public static let appSubsystem = "com.personal.novanotes"
    public static let schemaVersion = 1

    public let deviceID: String
    public let deviceDisplayName: String
    public let isIPad: Bool
    public let supportsOnDeviceFoundationModels: Bool
    public let isRunningInPreviews: Bool
    public let isRunningUnitTests: Bool

    public init(
        deviceID: String,
        deviceDisplayName: String,
        isIPad: Bool,
        supportsOnDeviceFoundationModels: Bool,
        isRunningInPreviews: Bool = false,
        isRunningUnitTests: Bool = false
    ) {
        self.deviceID = deviceID
        self.deviceDisplayName = deviceDisplayName
        self.isIPad = isIPad
        self.supportsOnDeviceFoundationModels = supportsOnDeviceFoundationModels
        self.isRunningInPreviews = isRunningInPreviews
        self.isRunningUnitTests = isRunningUnitTests
    }

    @MainActor
    public static func current(userDefaults: UserDefaults = .standard) -> AppEnvironment {
        let deviceIDKey = "nova.notes.stableDeviceID"
        let deviceID: String
        if let existing = userDefaults.string(forKey: deviceIDKey), !existing.isEmpty {
            deviceID = existing
        } else {
            let generated = UUID().uuidString
            userDefaults.set(generated, forKey: deviceIDKey)
            deviceID = generated
        }

        let env = ProcessInfo.processInfo.environment
        let isPreviews = env["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        let isTests = env["XCTestConfigurationFilePath"] != nil || NSClassFromString("XCTestCase") != nil

        #if canImport(UIKit)
        let isIPad = UIDevice.current.userInterfaceIdiom == .pad
        let displayName = UIDevice.current.name
        #elseif os(macOS)
        let isIPad = true
        let displayName = Host.current().localizedName ?? "Mac"
        #else
        let isIPad = false
        let displayName = "NOVA Device"
        #endif

        let supportsFM: Bool
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            supportsFM = true
        } else {
            supportsFM = false
        }
        #else
        supportsFM = false
        #endif

        return AppEnvironment(
            deviceID: deviceID,
            deviceDisplayName: displayName,
            isIPad: isIPad,
            supportsOnDeviceFoundationModels: supportsFM,
            isRunningInPreviews: isPreviews,
            isRunningUnitTests: isTests
        )
    }
}
