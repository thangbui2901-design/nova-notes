import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import NoteEngine

/// Full Notebook workspace managing Sections (chapters) and NotePages with live paper thumbnails.
public struct NotebookDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable private var router: NavigationRouter
    private let notebookID: UUID
    private let deviceID: String

    @State private var notebook: Notebook?
    @State private var sections: [NotebookSection] = []
    @State private var selectedSectionID: UUID? = nil
    @State private var pages: [NotePage] = []
    @State private var isAddingSection = false
    @State private var newSectionTitle = ""
    @State private var errorMessage: String?

    public init(notebookID: UUID, router: NavigationRouter, deviceID: String) {
        self.notebookID = notebookID
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let notebook {
                ScrollView {
                    VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                        notebookHeader(notebook)
                        sectionsFilterBar
                        pagesSection(notebook)
                    }
                    .padding(.vertical, NOVASpacing.lg)
                    .novaAdaptiveContainer()
                }
                .navigationTitle(notebook.title)
            } else {
                NOVAEmptyStateView(
                    systemImage: "book.closed",
                    title: "Notebook Not Found",
                    message: "This notebook may have been removed or is still synchronizing."
                )
            }
        }
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    isAddingSection = true
                } label: {
                    Label("Add Section", systemImage: "folder.badge.plus")
                }
                .disabled(notebook == nil)

                Button {
                    createAndOpenNewPage()
                } label: {
                    Label("New Page", systemImage: "doc.badge.plus")
                }
                .disabled(notebook == nil)
            }
        }
        .sheet(isPresented: $isAddingSection) {
            NavigationStack {
                Form {
                    SwiftUI.Section("Section / Chapter") {
                        TextField("e.g. Chapter 1: Foundations", text: $newSectionTitle)
                    }
                }
                .navigationTitle("New Section")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            newSectionTitle = ""
                            isAddingSection = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            addSection()
                        }
                        .disabled(newSectionTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    private func notebookHeader(_ notebook: Notebook) -> some View {
        let accent = Color(hex: notebook.coverColorHex)
        return NOVACard {
            HStack(spacing: NOVASpacing.md) {
                Image(systemName: notebook.coverIconName)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous).fill(accent))

                VStack(alignment: .leading, spacing: NOVASpacing.xxs) {
                    Text(notebook.title)
                        .novaTextStyle(NOVATypography.sectionTitle)
                    if let subject = notebook.subject {
                        Text(subject.name)
                            .novaTextStyle(NOVATypography.caption, color: Color(hex: subject.colorHex))
                    }
                    if !notebook.subtitle.isEmpty {
                        Text(notebook.subtitle)
                            .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                    }
                }
                Spacer()
                Button("New Page") {
                    createAndOpenNewPage()
                }
                .buttonStyle(NOVAButtonStyle(variant: .primary))
            }
        }
    }

    private var sectionsFilterBar: some View {
        VStack(alignment: .leading, spacing: NOVASpacing.xs) {
            HStack {
                Text("Sections")
                    .novaTextStyle(NOVATypography.cardTitle)
                Spacer()
                Button("+ Add Section") {
                    isAddingSection = true
                }
                .font(NOVATypography.caption)
                .foregroundStyle(NOVAColors.primaryAccent)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NOVASpacing.xs) {
                    Button {
                        selectedSectionID = nil
                        refreshPages()
                    } label: {
                        NOVABadge(
                            "All Pages",
                            tint: selectedSectionID == nil ? NOVAColors.primaryAccent : NOVAColors.inkSecondary
                        )
                    }
                    .buttonStyle(.plain)

                    ForEach(sections, id: \.id) { section in
                        Button {
                            selectedSectionID = section.id
                            refreshPages()
                        } label: {
                            NOVABadge(
                                section.title,
                                systemImage: "bookmark",
                                tint: selectedSectionID == section.id ? Color(hex: section.colorHex) : NOVAColors.inkSecondary
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                deleteSection(section)
                            } label: {
                                Label("Delete Section", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func pagesSection(_ notebook: Notebook) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            if let errorMessage {
                NOVABadge(errorMessage, systemImage: "exclamationmark.triangle", tint: NOVAColors.urgentCoral)
            }

            if pages.isEmpty {
                NOVAEmptyStateView(
                    systemImage: "doc.text",
                    title: "No Note Pages Yet",
                    message: "Add your first note page using \(notebook.defaultPaperTemplate?.name ?? "your default paper template").",
                    actionTitle: "Create First Page"
                ) {
                    createAndOpenNewPage()
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                    ForEach(pages, id: \.id) { page in
                        pageCard(page)
                    }
                }
            }
        }
    }

    private func pageCard(_ page: NotePage) -> some View {
        let pattern = NOVAPaperPattern(rawValue: page.paperTemplate?.styleRaw ?? "ruled") ?? .ruled
        let tone = NOVAPaperTone(rawValue: page.paperTemplate?.paperToneRaw ?? "ivory") ?? .ivory

        return Button {
            router.navigate(to: .noteEditor(page.id))
        } label: {
            NOVACard(padding: NOVASpacing.sm) {
                VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                    ZStack(alignment: .topLeading) {
                        PaperCanvasBackground(pattern: pattern, tone: tone, lineSpacing: 16)
                            .frame(height: 118)
                            .clipShape(RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous)
                                    .strokeBorder(NOVAColors.hairlineBorder, lineWidth: 1)
                            )

                        Text(page.plainTextContent.isEmpty ? "Empty page — tap to start writing" : page.plainTextContent)
                            .font(NOVATypography.caption)
                            .foregroundStyle(tone.isDarkPaper ? Color.white.opacity(0.85) : NOVAColors.inkPrimary.opacity(0.82))
                            .lineLimit(5)
                            .padding(NOVASpacing.xs)
                    }

                    HStack {
                        Text(page.title)
                            .novaTextStyle(NOVATypography.cardTitle)
                            .lineLimit(1)
                        Spacer()
                        if page.isBookmarked {
                            Image(systemName: "bookmark.fill")
                                .font(.caption)
                                .foregroundStyle(NOVAColors.reviewAmber)
                        }
                    }

                    HStack {
                        Text("Page \(page.pageIndex + 1)")
                            .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                        if let secTitle = page.section?.title {
                            Text("· \(secTitle)")
                                .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(page.updatedAt, style: .date)
                            .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkTertiary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                toggleBookmark(page)
            } label: {
                Label(page.isBookmarked ? "Remove Bookmark" : "Bookmark Page", systemImage: page.isBookmarked ? "bookmark.slash" : "bookmark")
            }
            Button(role: .destructive) {
                deletePage(page)
            } label: {
                Label("Delete Page", systemImage: "trash")
            }
        }
    }

    private func reload() {
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        do {
            notebook = try repo.fetchNotebook(by: notebookID)
            if let notebook {
                sections = repo.fetchActiveSections(in: notebook)
                pages = repo.fetchActivePages(in: notebook, sectionID: selectedSectionID)
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func refreshPages() {
        guard let notebook else { return }
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        pages = repo.fetchActivePages(in: notebook, sectionID: selectedSectionID)
    }

    private func addSection() {
        guard let notebook else { return }
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        do {
            let created = try repo.createSection(title: newSectionTitle, colorHex: notebook.coverColorHex, in: notebook)
            newSectionTitle = ""
            isAddingSection = false
            selectedSectionID = created.id
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteSection(_ section: NotebookSection) {
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        do {
            try repo.softDelete(section)
            if selectedSectionID == section.id {
                selectedSectionID = nil
            }
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func createAndOpenNewPage() {
        guard let notebook else { return }
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        let activeSection = sections.first { $0.id == selectedSectionID }
        do {
            let page = try repo.createPage(in: notebook, section: activeSection)
            reload()
            router.navigate(to: .noteEditor(page.id))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggleBookmark(_ page: NotePage) {
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        try? repo.toggleBookmark(page)
        reload()
    }

    private func deletePage(_ page: NotePage) {
        let repo = NotebookRepository(context: modelContext, deviceID: deviceID)
        try? repo.softDelete(page)
        reload()
    }
}
