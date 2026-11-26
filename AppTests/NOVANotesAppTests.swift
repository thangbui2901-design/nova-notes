import Testing
import Foundation
import AppCore
import DataLayer
import Persistence

@Suite("NOVANotes App Integration Smoke Tests")
struct NOVANotesAppTests {
    @Test("App persistence controller boots in-memory and seeds startup defaults")
    @MainActor
    func appBootstrapSmokeTest() throws {
        let controller = try PersistenceController(preferredMode: .inMemory)
        try controller.performStartupMaintenance()

        #expect(controller.activeMode == .inMemory)
        #expect(controller.syncStatusStore.snapshot.state == .synced)

        let settingsRepo = AppSettingsRepository(
            context: controller.container.mainContext,
            deviceID: controller.environment.deviceID
        )
        let settings = try settingsRepo.fetchOrCreateSettings()
        #expect(settings.preferOnDeviceAI == true)
        #expect(settings.externalAIConsentGranted == false)
    }
}
