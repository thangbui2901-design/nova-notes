import Testing
import Foundation
import SwiftData
@testable import AppCore
@testable import DataLayer
@testable import Persistence

@Suite("Persistence, Seeding, Soft-Delete & Reconciliation Tests", .serialized)
struct PersistenceTests {
    @MainActor
    private func makeTestController() throws -> PersistenceController {
        let env = AppEnvironment(
            deviceID: "test-ipad-001",
            deviceDisplayName: "Test iPad Pro",
            isIPad: true,
            supportsOnDeviceFoundationModels: false,
            isRunningUnitTests: true
        )
        return try PersistenceController(preferredMode: .inMemory, environment: env)
    }

    @Test("DefaultDataSeeder is idempotent across repeated invocations")
    @MainActor
    func seederIdempotency() throws {
        let controller = try makeTestController()
        try controller.performStartupMaintenance()
        try controller.performStartupMaintenance()

        let templateRepo = PaperTemplateRepository(context: controller.container.mainContext)
        let templates = try templateRepo.fetchActiveTemplates()
        #expect(templates.count == DefaultDataSeeder.builtInTemplates.count)

        let settings = try controller.container.mainContext.fetch(FetchDescriptor<AppSettings>())
        #expect(settings.count == 1)
    }

    @Test("SubjectRepository validates empty names and tracks syncVersion updates")
    @MainActor
    func subjectRepositoryCRUD() throws {
        let controller = try makeTestController()
        let repo = SubjectRepository(context: controller.container.mainContext, deviceID: "test-ipad-001")

        #expect(throws: NOVAError.validationFailed(field: "Subject Name", message: "Subject name cannot be empty.")) {
            try repo.createSubject(name: "   ")
        }

        let created = try repo.createSubject(name: "Organic Chemistry", detail: "Mechanisms", colorHex: "#059669")
        #expect(created.syncVersion == 1)

        try repo.updateSubject(created, name: "Organic Chemistry II", detail: "Synthesis", colorHex: "#059669", iconName: "flask", isPinned: true)
        #expect(created.syncVersion == 2)
        #expect(created.isPinned == true)

        let active = try repo.fetchActiveSubjects()
        #expect(active.count == 1)
        #expect(active.first?.name == "Organic Chemistry II")
    }

    @Test("SoftDeleteService cascades soft delete, restores cleanly, and purges expired tombstones")
    @MainActor
    func softDeleteRestoreAndPurge() throws {
        let controller = try makeTestController()
        let context = controller.container.mainContext

        let subject = Subject(name: "Physics", deviceID: "test-ipad-001")
        let notebook = Notebook(title: "Mechanics", deviceID: "test-ipad-001")
        let page = NotePage(title: "Newton's Laws", deviceID: "test-ipad-001")
        context.insert(subject)
        context.insert(notebook)
        context.insert(page)
        notebook.subject = subject
        notebook.subjectID = subject.id
        page.notebook = notebook
        page.notebookID = notebook.id
        try context.save()

        try SoftDeleteService.softDelete(subject: subject, cascadeToChildren: true, deviceID: "test-ipad-001", in: context)
        #expect(subject.isSoftDeleted == true)
        #expect(notebook.isSoftDeleted == true)
        #expect(page.isSoftDeleted == true)

        try SoftDeleteService.restore(subject: subject, restoreChildren: true, deviceID: "test-ipad-001", in: context)
        #expect(subject.isSoftDeleted == false)
        #expect(notebook.isSoftDeleted == false)
        #expect(page.isSoftDeleted == false)

        // Expire tombstone beyond 30 days and verify purge
        try SoftDeleteService.softDelete(subject: subject, cascadeToChildren: true, deviceID: "test-ipad-001", in: context)
        subject.deletedAt = Calendar.current.date(byAdding: .day, value: -45, to: Date())
        try context.save()

        let purged = try SoftDeleteService.purgeExpiredTombstones(olderThanDays: 30, in: context)
        #expect(purged == 1)
        #expect(try context.fetch(FetchDescriptor<Subject>()).isEmpty)
    }

    @Test("RelationshipReconciler relinks out-of-order CloudKit records using UUID hints")
    @MainActor
    func outOfOrderSyncReconciliation() throws {
        let controller = try makeTestController()
        let context = controller.container.mainContext

        // Simulate child Notebook arriving before parent Subject during CloudKit sync
        let subjectID = UUID()
        let orphanNotebook = Notebook(title: "Synced Before Parent", deviceID: "iphone-002")
        orphanNotebook.subjectID = subjectID
        context.insert(orphanNotebook)

        let orphanCard = Flashcard(frontText: "Q", backText: "A", deviceID: "iphone-002")
        let deckID = UUID()
        orphanCard.deckID = deckID
        context.insert(orphanCard)
        try context.save()

        // Now parent Subject and FlashcardDeck arrive later
        let parentSubject = Subject(id: subjectID, name: "History", deviceID: "ipad-001")
        let parentDeck = FlashcardDeck(id: deckID, title: "World History Deck", deviceID: "ipad-001")
        context.insert(parentSubject)
        context.insert(parentDeck)
        parentDeck.subject = parentSubject
        parentDeck.subjectID = parentSubject.id
        try context.save()

        let report = try RelationshipReconciler.reconcileAll(in: context, deviceID: "test-ipad-001")
        #expect(report.notebooksRelinked == 1)
        #expect(report.flashcardsRelinked == 1)
        #expect(orphanNotebook.subject?.id == subjectID)
        #expect(orphanCard.deck?.id == deckID)
    }
}
