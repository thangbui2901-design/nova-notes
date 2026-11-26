import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import NoteEngine

/// Detailed workspace view for a single Subject displaying its notebooks and quick notebook creation.
public struct SubjectDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable private var router: NavigationRouter
    private let subjectID: UUID
    private let deviceID: String

    @State private var subject: Subject?
    @State private var notebooks: [Notebook] = []
    @State private var isCreatingNotebook = false
    @State private var newNotebookTitle = ""
    @State private var newNotebookSubtitle = ""
    @State private var errorMessage: String?

    public init(subjectID: UUID, router: NavigationRouter, deviceID: String) {
        self.subjectID = subjectID
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let subject {
                ScrollView {
                    VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                        headerCard(subject)
                        notebooksGrid(subject)
                    }
                    .padding(.vertical, NOVASpacing.lg)
                    .novaAdaptiveContainer()
                }
                .navigationTitle(subject.name)
            } else {
                NOVAEmptyStateView(
                    systemImage: "folder.badge.questionmark",
                    title: "Subject Not Found",
                    message: "This subject may have been deleted or has not finished synchronizing yet."
                )
            }
        }
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreatingNotebook = true
                } label: {
                    Label("New Notebook", systemImage: "book.closed.fill")
                }
                .disabled(subject == nil)
            }
        }
        .sheet(isPresented: $isCreatingNotebook) {
            NavigationStack {
                Form {
                    SwiftUI.Section("New Notebook") {
                        TextField("Notebook title", text: $newNotebookTitle)
                        TextField("Subtitle or semester (optional)", text: $newNotebookSubtitle)
                    }
                }
                .navigationTitle("Add Notebook")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            newNotebookTitle = ""
                            newNotebookSubtitle = ""
                            isCreatingNotebook = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            createNotebook()
                        }
                        .disabled(newNotebookTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    private func headerCard(_ subject: Subject) -> some View {
        let accent = Color(hex: subject.colorHex)
        return NOVACard {
            HStack(spacing: NOVASpacing.md) {
                Image(systemName: subject.iconName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous).fill(accent))

                VStack(alignment: .leading, spacing: NOVASpacing.xxs) {
                    Text(subject.name)
                        .novaTextStyle(NOVATypography.sectionTitle)
                    if !subject.detail.isEmpty {
                        Text(subject.detail)
                            .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                    }
                    HStack(spacing: NOVASpacing.xs) {
                        NOVABadge("\(notebooks.count) notebooks", systemImage: "book.closed", tint: accent)
                        if let errorMessage {
                            NOVABadge(errorMessage, systemImage: "exclamationmark.triangle", tint: NOVAColors.urgentCoral)
                        }
                    }
                    .padding(.top, 2)
                }
                Spacer()
            }
        }
    }

    @ViewBuilder
    private func notebooksGrid(_ subject: Subject) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            Text("Notebooks")
                .novaTextStyle(NOVATypography.sectionTitle)

            if notebooks.isEmpty {
                NOVAEmptyStateView(
                    systemImage: "book.closed",
                    title: "No Notebooks in \(subject.name)",
                    message: "Create a notebook to organize lecture sections, typed notes, and handwritten pages.",
                    actionTitle: "Create Notebook"
                ) {
                    isCreatingNotebook = true
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                    ForEach(notebooks, id: \.id) { notebook in
                        let activePages = (notebook.notePages ?? []).filter { !$0.isSoftDeleted }.count
                        let activeSections = (notebook.sections ?? []).filter { !$0.isSoftDeleted }.count
                        Button {
                            router.navigate(to: .notebookDetail(notebook.id))
                        } label: {
                            NOVACard {
                                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                                    HStack {
                                        Image(systemName: notebook.coverIconName)
                                            .foregroundStyle(Color(hex: notebook.coverColorHex))
                                        Spacer()
                                        if notebook.isFavorite {
                                            Image(systemName: "star.fill")
                                                .font(.caption)
                                                .foregroundStyle(NOVAColors.reviewAmber)
                                        }
                                    }
                                    Text(notebook.title)
                                        .novaTextStyle(NOVATypography.cardTitle)
                                        .lineLimit(2)
                                    if !notebook.subtitle.isEmpty {
                                        Text(notebook.subtitle)
                                            .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                            .lineLimit(1)
                                    }
                                    Text("\(activeSections) sections · \(activePages) pages")
                                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkTertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func reload() {
        let targetID = subjectID
        let descriptor = FetchDescriptor<Subject>(
            predicate: #Predicate<Subject> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        do {
            subject = try modelContext.fetch(descriptor).first
            let notebookRepo = NotebookRepository(context: modelContext, deviceID: deviceID)
            notebooks = try notebookRepo.fetchActiveNotebooks(forSubjectID: subjectID)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func createNotebook() {
        guard let subject else { return }
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        do {
            let notebook = try repo.createNotebook(
                title: newNotebookTitle,
                subtitle: newNotebookSubtitle,
                coverColorHex: subject.colorHex,
                subject: subject
            )
            newNotebookTitle = ""
            newNotebookSubtitle = ""
            isCreatingNotebook = false
            reload()
            router.navigate(to: .notebookDetail(notebook.id))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
