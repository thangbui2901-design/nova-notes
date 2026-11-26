import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import Persistence

@main
struct NOVANotesApp: App {
    @State private var persistenceController: PersistenceController?
    @State private var bootstrapErrorMessage: String?
    @State private var router = NavigationRouter()
    @State private var theme = NOVATheme.default

    init() {
        do {
            #if NOVA_SIDELOAD
            // Sideload builds signed with a free Apple ID run strictly local-first SQLite without CloudKit entitlements.
            let controller = try PersistenceController(preferredMode: .localOnly)
            #else
            let controller = try PersistenceController()
            #endif
            try controller.performStartupMaintenance()
            _persistenceController = State(initialValue: controller)
            _bootstrapErrorMessage = State(initialValue: nil)
        } catch {
            _persistenceController = State(initialValue: nil)
            _bootstrapErrorMessage = State(initialValue: error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup {
            if let persistenceController {
                RootNavigationView(
                    persistenceController: persistenceController,
                    router: router
                )
                .environment(\.novaTheme, theme)
                .modelContainer(persistenceController.container)
            } else {
                DatabaseRecoveryView(
                    errorMessage: bootstrapErrorMessage ?? "Unknown persistence initialization error."
                )
            }
        }
    }
}

private struct DatabaseRecoveryView: View {
    let errorMessage: String

    var body: some View {
        NOVAEmptyStateView(
            systemImage: "externaldrive.badge.exclamationmark",
            title: "Unable to Open Learning Database",
            message: errorMessage
        )
        .novaCanvasSurface()
    }
}
