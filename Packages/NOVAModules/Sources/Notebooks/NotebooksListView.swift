import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer

/// All-notebooks library with subject filtering, favorites, paper template preview, and creation sheet.
public struct NotebooksListView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable private var router: NavigationRouter
    private let deviceID: String

    @State private var viewModel: NotebooksViewModel?
    @State private var isCreatingNotebook = false

    public init(router: NavigationRouter, deviceID: String) {
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let viewModel {
                content(viewModel: viewModel)
            } else {
                ProgressView("Loading notebooks…")
            }
        }
        .navigationTitle("Notebooks")
        .novaCanvasSurface()
        .onAppear {
            if viewModel == nil {
                let vm = NotebooksViewModel(context: modelContext, deviceID: deviceID)
                vm.reload()
                viewModel = vm
            } else {
                viewModel?.reload()
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreatingNotebook = true
                } label: {
                    Label("New Notebook", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isCreatingNotebook) {
            if let viewModel {
                NotebookCreationSheet(
                    subjects: viewModel.subjects,
                    templates: viewModel.templates
                ) { title, subtitle, colorHex, subject, template in
                    if let created = viewModel.createNotebook(
                        title: title,
                        subtitle: subtitle,
                        coverColorHex: colorHex,
                        subject: subject,
                        defaultPaperTemplate: template
                    ) {
                        router.navigate(to: .notebookDetail(created.id))
                        return true
                    }
                    return false
                }
            }
        }
    }

    @ViewBuilder
    private func content(viewModel: NotebooksViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                filterBar(viewModel: viewModel)

                if let errorMessage = viewModel.errorMessage {
                    NOVABadge(errorMessage, systemImage: "exclamationmark.triangle", tint: NOVAColors.urgentCoral)
                }

                if viewModel.filteredNotebooks.isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "book.closed",
                        title: "No Notebooks Found",
                        message: "Create a personal notebook with your preferred paper template to begin taking structured notes.",
                        actionTitle: "Create Notebook"
                    ) {
                        isCreatingNotebook = true
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                        ForEach(viewModel.filteredNotebooks, id: \.id) { notebook in
                            notebookCard(notebook, viewModel: viewModel)
                        }
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
        .searchable(
            text: Binding(
                get: { viewModel.searchText },
                set: { viewModel.searchText = $0 }
            ),
            prompt: "Search notebooks…"
        )
    }

    private func filterBar(viewModel: NotebooksViewModel) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NOVASpacing.xs) {
                ForEach(NotebookFilterMode.allCases) { mode in
                    Button {
                        viewModel.filterMode = mode
                    } label: {
                        NOVABadge(
                            mode.title,
                            tint: viewModel.filterMode == mode ? NOVAColors.primaryAccent : NOVAColors.inkSecondary
                        )
                    }
                    .buttonStyle(.plain)
                }

                if !viewModel.subjects.isEmpty {
                    Divider().frame(height: 18)

                    Button {
                        viewModel.selectedSubjectID = nil
                    } label: {
                        NOVABadge(
                            "All Subjects",
                            tint: viewModel.selectedSubjectID == nil ? NOVAColors.focusTeal : NOVAColors.inkSecondary
                        )
                    }
                    .buttonStyle(.plain)

                    ForEach(viewModel.subjects, id: \.id) { subject in
                        Button {
                            viewModel.selectedSubjectID = subject.id
                        } label: {
                            NOVABadge(
                                subject.name,
                                tint: viewModel.selectedSubjectID == subject.id ? Color(hex: subject.colorHex) : NOVAColors.inkSecondary
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func notebookCard(_ notebook: Notebook, viewModel: NotebooksViewModel) -> some View {
        let coverColor = Color(hex: notebook.coverColorHex)
        let pageCount = (notebook.notePages ?? []).filter { !$0.isSoftDeleted }.count
        let sectionCount = (notebook.sections ?? []).filter { !$0.isSoftDeleted }.count

        return Button {
            router.navigate(to: .notebookDetail(notebook.id))
        } label: {
            NOVACard(padding: NOVASpacing.sm) {
                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [coverColor, coverColor.opacity(0.76)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 112)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Image(systemName: notebook.coverIconName)
                                    .font(.title3)
                                    .foregroundStyle(.white.opacity(0.92))
                                Spacer()
                                if notebook.isFavorite {
                                    Image(systemName: "star.fill")
                                        .foregroundStyle(.yellow)
                                }
                            }
                            Spacer()
                            if let subjectName = notebook.subject?.name {
                                Text(subjectName)
                                    .font(NOVATypography.micro)
                                    .foregroundStyle(.white.opacity(0.85))
                                    .lineLimit(1)
                            }
                            Text(notebook.title)
                                .font(NOVATypography.cardTitle)
                                .foregroundStyle(.white)
                                .lineLimit(2)
                        }
                        .padding(NOVASpacing.sm)
                    }

                    HStack {
                        Text("\(sectionCount) sec · \(pageCount) pg")
                            .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                        Spacer()
                        Text(notebook.defaultPaperTemplate?.style.rawValue.capitalized ?? "Ruled")
                            .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                viewModel.toggleFavorite(notebook)
            } label: {
                Label(notebook.isFavorite ? "Remove Favorite" : "Favorite", systemImage: notebook.isFavorite ? "star.slash" : "star")
            }
            Button(role: .destructive) {
                viewModel.deleteNotebook(notebook)
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
        }
    }
}

public struct NotebookCreationSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let subjects: [Subject]
    private let templates: [PaperTemplate]
    private let onCreate: (String, String, String, Subject?, PaperTemplate?) -> Bool

    @State private var title: String = ""
    @State private var subtitle: String = ""
    @State private var colorHex: String = NOVAColors.subjectSwatches.first?.hex ?? "#2563EB"
    @State private var selectedSubjectID: UUID?
    @State private var selectedTemplateID: UUID?

    public init(
        subjects: [Subject],
        templates: [PaperTemplate],
        onCreate: @escaping (String, String, String, Subject?, PaperTemplate?) -> Bool
    ) {
        self.subjects = subjects
        self.templates = templates
        self.onCreate = onCreate
        _selectedSubjectID = State(initialValue: subjects.first?.id)
        _selectedTemplateID = State(initialValue: templates.first?.id)
    }

    public var body: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Notebook Info") {
                    TextField("Notebook title (e.g. Lecture Notes)", text: $title)
                    TextField("Subtitle (optional)", text: $subtitle)

                    Picker("Subject", selection: $selectedSubjectID) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(subjects, id: \.id) { subject in
                            Text(subject.name).tag(Optional(subject.id))
                        }
                    }

                    Picker("Default Paper Template", selection: $selectedTemplateID) {
                        ForEach(templates, id: \.id) { template in
                            Text(template.name).tag(Optional(template.id))
                        }
                    }
                }

                SwiftUI.Section("Cover Color") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40))], spacing: NOVASpacing.sm) {
                        ForEach(NOVAColors.subjectSwatches, id: \.hex) { swatch in
                            Button {
                                colorHex = swatch.hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: swatch.hex))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle().strokeBorder(Color.white, lineWidth: colorHex == swatch.hex ? 3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, NOVASpacing.xs)
                }
            }
            .navigationTitle("New Notebook")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let chosenSubject = subjects.first { $0.id == selectedSubjectID }
                        let chosenTemplate = templates.first { $0.id == selectedTemplateID }
                        if onCreate(title, subtitle, colorHex, chosenSubject, chosenTemplate) {
                            dismiss()
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
