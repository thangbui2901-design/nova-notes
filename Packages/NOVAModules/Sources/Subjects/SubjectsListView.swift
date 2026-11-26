import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer

/// Subject management screen with pinned/all grouping, search, and CRUD sheets.
public struct SubjectsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable private var router: NavigationRouter
    private let deviceID: String

    @State private var viewModel: SubjectsViewModel?
    @State private var isCreatingSubject = false
    @State private var editingSubject: Subject?

    public init(router: NavigationRouter, deviceID: String) {
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let viewModel {
                content(viewModel: viewModel)
            } else {
                ProgressView("Loading subjects…")
            }
        }
        .navigationTitle("Subjects")
        .novaCanvasSurface()
        .onAppear {
            if viewModel == nil {
                let vm = SubjectsViewModel(context: modelContext, deviceID: deviceID)
                vm.reload()
                viewModel = vm
            } else {
                viewModel?.reload()
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreatingSubject = true
                } label: {
                    Label("New Subject", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isCreatingSubject) {
            if let viewModel {
                SubjectEditorSheet(mode: .create) { name, detail, colorHex, iconName, _ in
                    viewModel.createSubject(name: name, detail: detail, colorHex: colorHex, iconName: iconName)
                }
            }
        }
        .sheet(item: $editingSubject) { subject in
            if let viewModel {
                SubjectEditorSheet(mode: .edit(subject)) { name, detail, colorHex, iconName, isPinned in
                    viewModel.updateSubject(
                        subject,
                        name: name,
                        detail: detail,
                        colorHex: colorHex,
                        iconName: iconName,
                        isPinned: isPinned
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func content(viewModel: SubjectsViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                if let errorMessage = viewModel.errorMessage {
                    NOVABadge(errorMessage, systemImage: "exclamationmark.triangle", tint: NOVAColors.urgentCoral)
                }

                if viewModel.filteredSubjects.isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "folder.badge.plus",
                        title: viewModel.searchText.isEmpty ? "No Subjects Yet" : "No Matching Subjects",
                        message: viewModel.searchText.isEmpty
                            ? "Create your first subject to organize notebooks, PDFs, flashcards, and quizzes into one connected study space."
                            : "Try another keyword or clear your search filter.",
                        actionTitle: viewModel.searchText.isEmpty ? "Create Subject" : nil,
                        action: viewModel.searchText.isEmpty ? { isCreatingSubject = true } : nil
                    )
                } else {
                    if !viewModel.pinnedSubjects.isEmpty {
                        subjectSection(title: "Pinned Subjects", items: viewModel.pinnedSubjects, viewModel: viewModel)
                    }
                    if !viewModel.regularSubjects.isEmpty {
                        subjectSection(
                            title: viewModel.pinnedSubjects.isEmpty ? "All Subjects" : "Other Subjects",
                            items: viewModel.regularSubjects,
                            viewModel: viewModel
                        )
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
            prompt: "Search subjects…"
        )
    }

    private func subjectSection(title: String, items: [Subject], viewModel: SubjectsViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            Text(title)
                .novaTextStyle(NOVATypography.sectionTitle)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                ForEach(items, id: \.id) { subject in
                    subjectCard(subject, viewModel: viewModel)
                }
            }
        }
    }

    private func subjectCard(_ subject: Subject, viewModel: SubjectsViewModel) -> some View {
        let accent = Color(hex: subject.colorHex)
        let activeNotebooks = (subject.notebooks ?? []).filter { !$0.isSoftDeleted }.count
        let activeDecks = (subject.flashcardDecks ?? []).filter { !$0.isSoftDeleted }.count

        return Button {
            router.navigate(to: .subjectDetail(subject.id))
        } label: {
            NOVACard {
                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                    HStack(spacing: NOVASpacing.sm) {
                        Image(systemName: subject.iconName)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous).fill(accent))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(subject.name)
                                .novaTextStyle(NOVATypography.cardTitle)
                                .lineLimit(1)
                            if !subject.detail.isEmpty {
                                Text(subject.detail)
                                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                        if subject.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption)
                                .foregroundStyle(accent)
                        }
                    }

                    HStack(spacing: NOVASpacing.xs) {
                        NOVABadge("\(activeNotebooks) notebooks", systemImage: "book.closed", tint: accent)
                        if activeDecks > 0 {
                            NOVABadge("\(activeDecks) decks", systemImage: "rectangle.stack", tint: NOVAColors.masterySage)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                viewModel.togglePin(subject)
            } label: {
                Label(subject.isPinned ? "Unpin" : "Pin", systemImage: subject.isPinned ? "pin.slash" : "pin")
            }
            Button {
                editingSubject = subject
            } label: {
                Label("Edit Subject", systemImage: "pencil")
            }
            Button(role: .destructive) {
                viewModel.deleteSubject(subject)
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
        }
    }
}

public struct SubjectEditorSheet: View {
    public enum Mode {
        case create
        case edit(Subject)
    }

    @Environment(\.dismiss) private var dismiss
    private let mode: Mode
    private let onSave: (String, String, String, String, Bool) -> Bool

    @State private var name: String
    @State private var detail: String
    @State private var colorHex: String
    @State private var iconName: String
    @State private var isPinned: Bool

    public init(mode: Mode, onSave: @escaping (String, String, String, String, Bool) -> Bool) {
        self.mode = mode
        self.onSave = onSave
        switch mode {
        case .create:
            _name = State(initialValue: "")
            _detail = State(initialValue: "")
            _colorHex = State(initialValue: NOVAColors.subjectSwatches.first?.hex ?? "#2563EB")
            _iconName = State(initialValue: "book.closed")
            _isPinned = State(initialValue: false)
        case .edit(let subject):
            _name = State(initialValue: subject.name)
            _detail = State(initialValue: subject.detail)
            _colorHex = State(initialValue: subject.colorHex)
            _iconName = State(initialValue: subject.iconName)
            _isPinned = State(initialValue: subject.isPinned)
        }
    }

    public var body: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Subject Details") {
                    TextField("Subject name (e.g. Linear Algebra)", text: $name)
                    TextField("Short description (optional)", text: $detail)
                    if case .edit = mode {
                        Toggle("Pin to top", isOn: $isPinned)
                    }
                }

                SwiftUI.Section("Accent Color") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40))], spacing: NOVASpacing.sm) {
                        ForEach(NOVAColors.subjectSwatches, id: \.hex) { swatch in
                            Button {
                                colorHex = swatch.hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: swatch.hex))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white, lineWidth: colorHex == swatch.hex ? 3 : 0)
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color(hex: swatch.hex), lineWidth: colorHex == swatch.hex ? 1.5 : 0)
                                            .padding(-2)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(swatch.name)
                        }
                    }
                    .padding(.vertical, NOVASpacing.xs)
                }

                SwiftUI.Section("Icon") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: NOVASpacing.sm) {
                        ForEach(SubjectsViewModel.availableIcons, id: \.self) { symbol in
                            Button {
                                iconName = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 18, weight: .medium))
                                    .frame(width: 40, height: 40)
                                    .foregroundStyle(iconName == symbol ? .white : NOVAColors.inkPrimary)
                                    .background(
                                        RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous)
                                            .fill(iconName == symbol ? Color(hex: colorHex) : NOVAColors.secondarySurface)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, NOVASpacing.xs)
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if onSave(name, detail, colorHex, iconName, isPinned) {
                            dismiss()
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var title: String {
        switch mode {
        case .create: return "New Subject"
        case .edit: return "Edit Subject"
        }
    }
}
