import Testing
import Foundation
@testable import AppCore

@Suite("AppCore Foundation Tests")
struct AppCoreTests {
    @Test("AIConsentPolicy blocks external AI without explicit consent")
    func externalAIBlockedByDefault() {
        let policy = AIConsentPolicy()
        #expect(throws: NOVAError.aiExternalConsentRequired) {
            try policy.validateExecution(for: .externalCloudProvider)
        }
    }

    @Test("AIConsentPolicy always allows on-device Foundation Models")
    func onDeviceAIAllowedWithoutExternalConsent() throws {
        let policy = AIConsentPolicy()
        try policy.validateExecution(for: .onDeviceFoundationModels)
    }

    @Test("AIConsentPolicy permits external AI once consent date is recorded")
    func externalAIAllowedWithConsent() throws {
        let policy = AIConsentPolicy(
            allowExternalCloudAI: true,
            allowedExternalProviderName: "CustomEndpoint",
            consentedAt: Date()
        )
        try policy.validateExecution(for: .externalCloudProvider)
    }

    @Test("HexColorValidator normalizes valid colors and falls back safely")
    func hexNormalization() {
        #expect(HexColorValidator.normalizedHex("2563eb") == "#2563EB")
        #expect(HexColorValidator.normalizedHex(" #059669 ") == "#059669")
        #expect(HexColorValidator.normalizedHex("not-a-hex", fallback: "#111111") == "#111111")
    }

    @Test("NavigationRouter pushes, pops, and switches sections cleanly")
    @MainActor
    func routerNavigationLifecycle() {
        let router = NavigationRouter()
        let subjectID = UUID()
        let notebookID = UUID()

        router.navigate(to: .subjectDetail(subjectID))
        router.navigate(to: .notebookDetail(notebookID))
        #expect(router.navigationPath.count == 2)

        router.pop()
        #expect(router.navigationPath == [.subjectDetail(subjectID)])

        router.switchSection(.study, clearStack: true)
        #expect(router.selectedSection == .study)
        #expect(router.navigationPath.isEmpty)
    }

    @Test("SyncState covers all five mandatory states")
    func syncStateCoverage() {
        #expect(SyncState.allCases.count == 5)
        #expect(SyncState.allCases.contains(.synced))
        #expect(SyncState.allCases.contains(.syncing))
        #expect(SyncState.allCases.contains(.waitingForNetwork))
        #expect(SyncState.allCases.contains(.pending))
        #expect(SyncState.allCases.contains(.failed))
    }
}
