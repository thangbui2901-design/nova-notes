import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import NoteEngine
import AudioEngine

/// Rich typed note editor layered directly over live NOVA vector paper templates.
public struct NoteEditorView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let pageID: UUID
    private let deviceID: String

    @State private var viewModel: NoteEditorViewModel?
    @State private var audioService = LectureAudioService()
    @State private var isTagSheetPresented = false
    @State private var newTagText = ""

    public init(pageID: UUID, router: NavigationRouter, deviceID: String) {
        self.pageID = pageID
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let viewModel {
                if viewModel.page != nil {
                    editorWorkspace(viewModel: viewModel)
                } else {
                    NOVAEmptyStateView(
                        systemImage: "doc.questionmark",
                        title: "Note Page Not Found",
                        message: "This page may have been deleted or has not synced yet."
                    )
                }
            } else {
                ProgressView("Opening note…")
            }
        }
        .novaCanvasSurface()
        .onAppear {
            if viewModel == nil {
                let vm = NoteEditorViewModel(pageID: pageID, context: modelContext, deviceID: deviceID)
                vm.load()
                viewModel = vm
            }
        }
        .onDisappear {
            viewModel?.saveNow()
        }
        .sheet(isPresented: $isTagSheetPresented) {
            if let viewModel {
                tagManagementSheet(viewModel: viewModel)
            }
        }
    }

    @ViewBuilder
    private func editorWorkspace(viewModel: NoteEditorViewModel) -> some View {
        let pattern = NOVAPaperPattern(rawValue: viewModel.selectedTemplate?.styleRaw ?? "ruled") ?? .ruled
        let tone = NOVAPaperTone(rawValue: viewModel.selectedTemplate?.paperToneRaw ?? "ivory") ?? .ivory
        let lineSpacing = CGFloat(viewModel.selectedTemplate?.lineSpacingPoints ?? 28)

        VStack(spacing: 0) {
            metadataBar(viewModel: viewModel)
            Divider()
            formattingToolbar(viewModel: viewModel)
            Divider()

            ZStack(alignment: .topLeading) {
                PaperCanvasBackground(pattern: pattern, tone: tone, lineSpacing: lineSpacing)
                    .ignoresSafeArea(edges: .bottom)

                if viewModel.isPreviewMode {
                    ScrollView {
                        VStack(alignment: .leading, spacing: NOVASpacing.md) {
                            Text(viewModel.title)
                                .novaTextStyle(
                                    NOVATypography.displayTitle,
                                    color: tone.isDarkPaper ? .white : NOVAColors.inkPrimary
                                )

                            if let attributed = try? AttributedString(
                                markdown: viewModel.markdownContent,
                                options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
                            ) {
                                Text(attributed)
                                    .font(NOVATypography.editorialBody)
                                    .foregroundStyle(tone.isDarkPaper ? Color.white.opacity(0.92) : NOVAColors.inkPrimary)
                                    .lineSpacing(NOVATypography.comfortableLineSpacing)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Text(viewModel.markdownContent)
                                    .font(NOVATypography.editorialBody)
                                    .foregroundStyle(tone.isDarkPaper ? Color.white.opacity(0.92) : NOVAColors.inkPrimary)
                                    .lineSpacing(NOVATypography.comfortableLineSpacing)
                            }
                        }
                        .padding(NOVASpacing.lg)
                        .frame(maxWidth: 820, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    TextEditor(
                        text: Binding(
                            get: { viewModel.markdownContent },
                            set: { newValue in
                                viewModel.markdownContent = newValue
                                viewModel.scheduleAutoSave()
                            }
                        )
                    )
                    .font(NOVATypography.body)
                    .foregroundStyle(tone.isDarkPaper ? Color.white.opacity(0.94) : NOVAColors.inkPrimary)
                    .lineSpacing(NOVATypography.comfortableLineSpacing)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, NOVASpacing.lg)
                    .padding(.vertical, NOVASpacing.md)
                }
            }

            Divider()
            footerStatusBar(viewModel: viewModel)
        }
        .navigationTitle(viewModel.page?.notebook?.title ?? "Note")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    viewModel.toggleBookmark()
                } label: {
                    Image(systemName: viewModel.isBookmarked ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(viewModel.isBookmarked ? "Remove bookmark" : "Bookmark note")

                Button {
                    viewModel.isPreviewMode.toggle()
                } label: {
                    Image(systemName: viewModel.isPreviewMode ? "pencil" : "eye")
                }
                .accessibilityLabel(viewModel.isPreviewMode ? "Switch to edit mode" : "Preview Markdown")

                Button("Save") {
                    viewModel.saveNow()
                }
                .disabled(!viewModel.hasUnsavedChanges)
            }
        }
    }

    private func metadataBar(viewModel: NoteEditorViewModel) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.xs) {
            TextField(
                "Note title…",
                text: Binding(
                    get: { viewModel.title },
                    set: { newValue in
                        viewModel.title = newValue
                        viewModel.scheduleAutoSave()
                    }
                )
            )
            .font(NOVATypography.sectionTitle)
            .textFieldStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NOVASpacing.sm) {
                    Picker("Paper", selection: Binding(
                        get: { viewModel.selectedTemplateID },
                        set: { newValue in
                            viewModel.selectedTemplateID = newValue
                            viewModel.saveNow()
                        }
                    )) {
                        ForEach(viewModel.availableTemplates, id: \.id) { template in
                            Text(template.name).tag(Optional(template.id))
                        }
                    }
                    .pickerStyle(.menu)
                    .font(NOVATypography.caption)

                    if !viewModel.availableSections.isEmpty {
                        Picker("Section", selection: Binding(
                            get: { viewModel.selectedSectionID },
                            set: { newValue in
                                viewModel.selectedSectionID = newValue
                                viewModel.saveNow()
                            }
                        )) {
                            Text("Unfiled").tag(Optional<UUID>.none)
                            ForEach(viewModel.availableSections, id: \.id) { section in
                                Text(section.title).tag(Optional(section.id))
                            }
                        }
                        .pickerStyle(.menu)
                        .font(NOVATypography.caption)
                    }

                    Button {
                        isTagSheetPresented = true
                    } label: {
                        NOVABadge(
                            viewModel.attachedTags.isEmpty ? "Add Tags" : "\(viewModel.attachedTags.count) Tags",
                            systemImage: "tag",
                            tint: NOVAColors.focusTeal
                        )
                    }
                    .buttonStyle(.plain)

                    ForEach(viewModel.attachedTags, id: \.id) { tag in
                        NOVABadge("#\(tag.name)", tint: Color(hex: tag.colorHex))
                    }
                }
            }
        }
        .padding(.horizontal, NOVASpacing.md)
        .padding(.vertical, NOVASpacing.sm)
        .background(NOVAColors.elevatedSurface)
    }

    private func formattingToolbar(viewModel: NoteEditorViewModel) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NOVASpacing.xs) {
                ForEach(MarkdownSnippet.allCases) { snippet in
                    Button {
                        if viewModel.isPreviewMode {
                            viewModel.isPreviewMode = false
                        }
                        viewModel.insertSnippet(snippet)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: snippet.systemImage)
                                .font(.caption)
                            Text(snippet.label)
                                .font(NOVATypography.caption)
                        }
                        .padding(.horizontal, NOVASpacing.xs + 2)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: NOVARadius.sm, style: .continuous)
                                .fill(NOVAColors.secondarySurface)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Divider().frame(height: 18)

                Button {
                    viewModel.saveNow()
                    router.navigate(to: .drawingCanvas(pageID))
                } label: {
                    NOVABadge("Vẽ Apple Pencil", systemImage: "pencil.tip", tint: NOVAColors.primaryAccent)
                }
                .buttonStyle(.plain)

                Button {
                    if audioService.isRecording {
                        if let page = viewModel.page {
                            _ = audioService.stopRecordingAndAttach(to: page, in: modelContext, deviceID: deviceID)
                        }
                    } else {
                        audioService.startRecording()
                    }
                } label: {
                    NOVABadge(
                        audioService.isRecording ? "Dừng ghi âm" : "Ghi âm",
                        systemImage: audioService.isRecording ? "stop.circle.fill" : "mic.fill",
                        tint: audioService.isRecording ? NOVAColors.urgentCoral : NOVAColors.focusTeal
                    )
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.saveNow()
                    router.navigate(to: .aiContextAction(
                        entityType: "NotePage",
                        entityID: pageID,
                        promptHint: "Giải thích và tóm tắt ghi chú '\(viewModel.title)'"
                    ))
                } label: {
                    NOVABadge("Hỏi NOVA AI", systemImage: "sparkles", tint: NOVAColors.aiAccent)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, NOVASpacing.md)
            .padding(.vertical, NOVASpacing.xs)
        }
        .background(NOVAColors.elevatedSurface.opacity(0.92))
    }

    private func footerStatusBar(viewModel: NoteEditorViewModel) -> some View {
        HStack(spacing: NOVASpacing.md) {
            Text("\(viewModel.wordCount) words · \(viewModel.estimatedReadingMinutes) min read")
                .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)

            Spacer()

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.urgentCoral)
                    .lineLimit(1)
            } else if viewModel.hasUnsavedChanges {
                Text("Saving…")
                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.reviewAmber)
            } else {
                Label("Saved locally", systemImage: "checkmark.circle.fill")
                    .font(NOVATypography.caption)
                    .foregroundStyle(NOVAColors.masterySage)
            }

            HStack(spacing: NOVASpacing.xs) {
                Button {
                    if let prevID = viewModel.previousPageID {
                        viewModel.saveNow()
                        router.pop()
                        router.navigate(to: .noteEditor(prevID))
                    }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(viewModel.previousPageID == nil)

                Button {
                    if let nextID = viewModel.nextPageID {
                        viewModel.saveNow()
                        router.pop()
                        router.navigate(to: .noteEditor(nextID))
                    }
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(viewModel.nextPageID == nil)
            }
        }
        .padding(.horizontal, NOVASpacing.md)
        .padding(.vertical, NOVASpacing.xs)
        .background(NOVAColors.elevatedSurface)
    }

    private func tagManagementSheet(viewModel: NoteEditorViewModel) -> some View {
        NavigationStack {
            List {
                SwiftUI.Section("Add New Tag") {
                    HStack {
                        TextField("e.g. Midterm, Formula, Quan trọng", text: $newTagText)
                        Button("Add") {
                            let tagName = newTagText
                            newTagText = ""
                            viewModel.addTag(named: tagName)
                        }
                        .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                if !viewModel.attachedTags.isEmpty {
                    SwiftUI.Section("Attached to This Note") {
                        ForEach(viewModel.attachedTags, id: \.id) { tag in
                            HStack {
                                Text("#\(tag.name)")
                                Spacer()
                                Button(role: .destructive) {
                                    viewModel.removeTag(tag)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                }
                            }
                        }
                    }
                }

                let unattached = viewModel.allTags.filter { candidate in
                    !viewModel.attachedTags.contains(where: { $0.id == candidate.id })
                }
                if !unattached.isEmpty {
                    SwiftUI.Section("Existing Personal Tags") {
                        ForEach(unattached, id: \.id) { tag in
                            Button {
                                viewModel.addTag(named: tag.name)
                            } label: {
                                HStack {
                                    Text("#\(tag.name)")
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(NOVAColors.primaryAccent)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Note Tags")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { isTagSheetPresented = false }
                }
            }
        }
    }
}
