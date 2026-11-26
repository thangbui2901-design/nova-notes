import Foundation
import Observation
import SwiftData
import AppCore
import DataLayer
import Persistence
import NoteEngine

@MainActor
@Observable
public final class SubjectsViewModel {
    public var searchText: String = ""
    public var subjects: [Subject] = []
    public var errorMessage: String?

    private let subjectRepository: SubjectRepository
    private let notebookRepository: NotebookRepository

    public static let availableIcons: [String] = [
        "book.closed", "function", "atom", "flask", "cpu",
        "globe.asia.australia", "brain.head.profile", "text.book.closed",
        "chart.bar.xaxis", "music.note", "paintbrush", "scale.3d"
    ]

    public init(context: ModelContext, deviceID: String) {
        self.subjectRepository = SubjectRepository(context: context, deviceID: deviceID)
        self.notebookRepository = NotebookRepository(context: context, deviceID: deviceID)
    }

    public var filteredSubjects: [Subject] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return subjects }
        let query = trimmed.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return subjects.filter { subject in
            let hay = "\(subject.name) \(subject.detail)".folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            return hay.contains(query)
        }
    }

    public var pinnedSubjects: [Subject] {
        filteredSubjects.filter(\.isPinned)
    }

    public var regularSubjects: [Subject] {
        filteredSubjects.filter { !$0.isPinned }
    }

    public func reload() {
        do {
            subjects = try subjectRepository.fetchActiveSubjects()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func createSubject(name: String, detail: String, colorHex: String, iconName: String) -> Bool {
        do {
            try subjectRepository.createSubject(name: name, detail: detail, colorHex: colorHex, iconName: iconName)
            reload()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public func updateSubject(
        _ subject: Subject,
        name: String,
        detail: String,
        colorHex: String,
        iconName: String,
        isPinned: Bool
    ) -> Bool {
        do {
            try subjectRepository.updateSubject(
                subject,
                name: name,
                detail: detail,
                colorHex: colorHex,
                iconName: iconName,
                isPinned: isPinned
            )
            reload()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public func togglePin(_ subject: Subject) {
        _ = updateSubject(
            subject,
            name: subject.name,
            detail: subject.detail,
            colorHex: subject.colorHex,
            iconName: subject.iconName,
            isPinned: !subject.isPinned
        )
    }

    public func deleteSubject(_ subject: Subject) {
        do {
            try subjectRepository.softDelete(subject)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func createNotebook(title: String, subtitle: String, colorHex: String, in subject: Subject) -> Notebook? {
        do {
            let notebook = try notebookRepository.createNotebook(
                title: title,
                subtitle: subtitle,
                coverColorHex: colorHex,
                subject: subject
            )
            reload()
            return notebook
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
