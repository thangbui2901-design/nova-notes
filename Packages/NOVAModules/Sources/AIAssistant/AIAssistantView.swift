import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import AIEngine
import StudyEngine

/// Centralized NOVA AI workspace covering Tutor Chat, 8 AI Study Generators, Editable Mind Map, and Knowledge Search.
public struct AIAssistantView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let deviceID: String
    private let initialPromptHint: String?

    @State private var activeTab: AITab = .tutor
    @State private var conversations: [AIConversation] = []
    @State private var activeConversation: AIConversation?
    @State private var chatInput: String = ""
    @State private var complexity: ExplanationComplexity = .balanced
    @State private var isWorking = false
    @State private var statusMessage: String?

    // Source material picker
    @State private var notes: [NotePage] = []
    @State private var pdfs: [DataLayer.PDFDocument] = []
    @State private var selectedSourceText: String = ""
    @State private var selectedSourceTitle: String = "Tài liệu học tập"
    @State private var selectedSourceID: UUID? = nil
    @State private var selectedSourceType: String = "NotePage"

    // Generated reviewable outputs
    @State private var latestSummary: AISummary?
    @State private var draftFlashcards: [DraftFlashcard] = []
    @State private var draftQuizQuestions: [DraftQuizQuestion] = []
    @State private var activeMindMapRoot: MindMapNode?
    @State private var activeMindMapMaterial: AIStudyMaterial?
    @State private var newBranchTitle: String = ""

    // AI Knowledge Search
    @State private var ragQuery: String = ""
    @State private var ragResponse: AIGenerationResponse?

    public enum AITab: String, CaseIterable, Identifiable {
        case tutor = "Gia sư AI"
        case tools = "Tạo học liệu"
        case mindMap = "Sơ đồ tư duy"
        case knowledge = "Hỏi tri thức"
        public var id: String { rawValue }
    }

    public init(router: NavigationRouter, deviceID: String, initialPromptHint: String? = nil) {
        self.router = router
        self.deviceID = deviceID
        self.initialPromptHint = initialPromptHint
    }

    public var body: some View {
        VStack(spacing: 0) {
            Picker("Chế độ NOVA AI", selection: $activeTab) {
                ForEach(AITab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(NOVASpacing.md)
            .background(NOVAColors.elevatedSurface)

            Divider()

            switch activeTab {
            case .tutor: tutorTabView
            case .tools: aiGeneratorsTabView
            case .mindMap: mindMapTabView
            case .knowledge: knowledgeSearchTabView
            }
        }
        .navigationTitle("NOVA AI")
        .novaCanvasSurface()
        .onAppear {
            loadInitialData()
            if let initialPromptHint, !initialPromptHint.isEmpty, chatInput.isEmpty {
                chatInput = initialPromptHint
            }
        }
    }

    // MARK: - Tab 1: AI Tutor Chat

    private var tutorTabView: some View {
        VStack(spacing: 0) {
            HStack(spacing: NOVASpacing.sm) {
                AIGeneratedBadge(isOnDevice: true)
                Picker("Độ sâu", selection: $complexity) {
                    ForEach(ExplanationComplexity.allCases) { level in
                        Text(level.rawValue).tag(level)
                    }
                }
                .pickerStyle(.menu)
                .font(NOVATypography.caption)
                Spacer()
                Button("+ Hội thoại mới") {
                    createNewConversation()
                }
                .font(NOVATypography.caption)
                .foregroundStyle(NOVAColors.primaryAccent)
            }
            .padding(.horizontal, NOVASpacing.md)
            .padding(.vertical, NOVASpacing.xs)
            .background(NOVAColors.elevatedSurface)

            ScrollView {
                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                    let messages = (activeConversation?.messages ?? [])
                        .filter { !$0.isSoftDeleted }
                        .sorted { $0.orderIndex < $1.orderIndex }

                    if messages.isEmpty {
                        NOVAEmptyStateView(
                            systemImage: "sparkles",
                            title: "Xin chào! Mình là Gia sư NOVA AI",
                            message: "Hỏi bất kỳ khái niệm khó nào, yêu cầu ví dụ từng bước hoặc giải thích dựa trên ghi chú & PDF của bạn."
                        )
                    } else {
                        ForEach(messages, id: \.id) { msg in
                            messageBubble(msg)
                        }
                    }
                }
                .padding(NOVASpacing.md)
                .novaAdaptiveContainer()
            }

            Divider()

            HStack(spacing: NOVASpacing.sm) {
                TextField("Hỏi NOVA AI giải thích từng bước…", text: $chatInput, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: NOVARadius.md).fill(NOVAColors.secondarySurface))

                Button {
                    sendMessage()
                } label: {
                    Image(systemName: isWorking ? "hourglass" : "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(NOVAColors.primaryAccent)
                }
                .disabled(chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isWorking)
            }
            .padding(NOVASpacing.md)
            .background(NOVAColors.elevatedSurface)
        }
    }

    private func messageBubble(_ msg: AIMessage) -> some View {
        let isAssistant = msg.role == .assistant
        return HStack {
            if !isAssistant { Spacer(minLength: 48) }
            NOVACard(padding: NOVASpacing.sm, isAIGenerated: isAssistant) {
                VStack(alignment: .leading, spacing: 6) {
                    if isAssistant {
                        AIGeneratedBadge(isOnDevice: true)
                    }
                    Text(msg.content)
                        .novaTextStyle(NOVATypography.body)
                    let refs = (msg.sourceReferences ?? []).filter { !$0.isSoftDeleted }
                    if !refs.isEmpty {
                        Divider()
                        ForEach(refs, id: \.id) { ref in
                            NOVABadge("Nguồn: \(ref.sourceTitle)", systemImage: "link", tint: NOVAColors.aiAccent)
                        }
                    }
                }
            }
            if isAssistant { Spacer(minLength: 48) }
        }
    }

    // MARK: - Tab 2: AI Generators (Summarizer, Flashcards, Quiz, Study Plan, Writing)

    private var aiGeneratorsTabView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                NOVACard {
                    VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                        Text("1. Chọn nguồn tài liệu hoặc dán nội dung")
                            .novaTextStyle(NOVATypography.cardTitle)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: NOVASpacing.xs) {
                                ForEach(notes.prefix(8), id: \.id) { note in
                                    Button {
                                        selectedSourceTitle = note.title
                                        selectedSourceText = note.plainTextContent.isEmpty ? note.markdownContent : note.plainTextContent
                                        selectedSourceID = note.id
                                        selectedSourceType = "NotePage"
                                    } label: {
                                        NOVABadge(
                                            note.title,
                                            systemImage: "doc.text",
                                            tint: selectedSourceID == note.id ? NOVAColors.primaryAccent : NOVAColors.inkSecondary
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                                ForEach(pdfs.prefix(6), id: \.id) { pdf in
                                    Button {
                                        selectedSourceTitle = pdf.title
                                        selectedSourceText = pdf.indexedTextSummary
                                        selectedSourceID = pdf.id
                                        selectedSourceType = "PDFDocument"
                                    } label: {
                                        NOVABadge(
                                            pdf.title,
                                            systemImage: "doc.richtext",
                                            tint: selectedSourceID == pdf.id ? NOVAColors.focusTeal : NOVAColors.inkSecondary
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        TextField("Tiêu đề chủ đề", text: $selectedSourceTitle)
                            .textFieldStyle(.roundedBorder)

                        TextEditor(text: $selectedSourceText)
                            .frame(minHeight: 110)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: NOVARadius.sm).fill(NOVAColors.secondarySurface))
                            .scrollContentBackground(.hidden)
                    }
                }

                // Action grid
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: NOVASpacing.sm)], spacing: NOVASpacing.sm) {
                    aiActionButton("Tóm tắt AI", icon: "text.alignleft") { runSummarize() }
                    aiActionButton("Tạo Flashcards", icon: "rectangle.stack.badge.plus") { runFlashcards() }
                    aiActionButton("Tạo Quiz 4 dạng", icon: "checklist") { runQuiz() }
                    aiActionButton("Tạo Mind Map", icon: "point.3.connected.trianglepath.dotted") { runMindMap() }
                    aiActionButton("Lập lịch học AI", icon: "calendar.badge.clock") { runStudyPlan() }
                    aiActionButton("Viết lại dễ hiểu", icon: "wand.and.stars") { runRewrite() }
                }

                if let statusMessage {
                    NOVABadge(statusMessage, systemImage: "checkmark.circle", tint: NOVAColors.masterySage)
                }

                if let latestSummary {
                    NOVACard(isAIGenerated: true) {
                        VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                            AIGeneratedBadge(isOnDevice: true)
                            Text(latestSummary.title).novaTextStyle(NOVATypography.cardTitle)
                            Text(latestSummary.summaryMarkdown).novaTextStyle(NOVATypography.body)
                        }
                    }
                }

                if !draftFlashcards.isEmpty {
                    NOVACard(isAIGenerated: true) {
                        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                            HStack {
                                Text("Chỉnh sửa Flashcards trước khi lưu (\(draftFlashcards.count))")
                                    .novaTextStyle(NOVATypography.cardTitle)
                                Spacer()
                                Button("Lưu vào bộ thẻ") {
                                    saveDraftFlashcards()
                                }
                                .buttonStyle(NOVAButtonStyle(variant: .ai))
                            }
                            ForEach($draftFlashcards) { $card in
                                VStack(alignment: .leading, spacing: 4) {
                                    TextField("Câu hỏi", text: $card.front).textFieldStyle(.roundedBorder)
                                    TextField("Đáp án", text: $card.back).textFieldStyle(.roundedBorder)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }

                if !draftQuizQuestions.isEmpty {
                    NOVACard(isAIGenerated: true) {
                        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                            HStack {
                                Text("Bài kiểm tra AI (\(draftQuizQuestions.count) câu)")
                                    .novaTextStyle(NOVATypography.cardTitle)
                                Spacer()
                                Button("Lưu & Làm bài") {
                                    saveAndOpenQuiz()
                                }
                                .buttonStyle(NOVAButtonStyle(variant: .ai))
                            }
                            ForEach(draftQuizQuestions) { q in
                                Text("• [\(q.type.rawValue)] \(q.prompt)")
                                    .novaTextStyle(NOVATypography.callout)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
    }

    private func aiActionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                Text(title)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(NOVAButtonStyle(variant: .secondary))
        .disabled(selectedSourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isWorking)
    }

    // MARK: - Tab 3: Interactive Editable AI Mind Map

    private var mindMapTabView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                if let root = activeMindMapRoot {
                    NOVACard(isAIGenerated: true) {
                        VStack(alignment: .leading, spacing: NOVASpacing.md) {
                            HStack {
                                AIGeneratedBadge(isOnDevice: true)
                                Text("Sơ đồ tư duy có thể chỉnh sửa").novaTextStyle(NOVATypography.cardTitle)
                                Spacer()
                            }
                            MindMapTreeCanvasView(root: root)
                        }
                    }

                    NOVACard {
                        HStack {
                            TextField("Thêm nhánh kiến thức mới…", text: $newBranchTitle)
                                .textFieldStyle(.roundedBorder)
                            Button("Thêm nhánh") {
                                addMindMapBranch()
                            }
                            .buttonStyle(NOVAButtonStyle(variant: .primary))
                            .disabled(newBranchTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                } else {
                    NOVAEmptyStateView(
                        systemImage: "point.3.connected.trianglepath.dotted",
                        title: "Chưa có Sơ đồ tư duy",
                        message: "Chuyển sang tab 'Tạo học liệu', chọn một ghi chú hoặc PDF rồi bấm 'Tạo Mind Map' để NOVA vẽ sơ đồ phân cấp cho bạn.",
                        actionTitle: "Sang tab Tạo học liệu"
                    ) {
                        activeTab = .tools
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
    }

    // MARK: - Tab 4: AI Knowledge Search (Source-Grounded Local RAG)

    private var knowledgeSearchTabView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                NOVACard {
                    VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                        Text("Tìm & Hỏi đáp trên toàn bộ Tri thức cá nhân")
                            .novaTextStyle(NOVATypography.cardTitle)
                        HStack {
                            TextField("Nhập khái niệm cần tra cứu trong ghi chú & PDF…", text: $ragQuery)
                                .textFieldStyle(.roundedBorder)
                            Button("Tra cứu") {
                                runKnowledgeSearch()
                            }
                            .buttonStyle(NOVAButtonStyle(variant: .ai))
                            .disabled(ragQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isWorking)
                        }
                    }
                }

                if let ragResponse {
                    NOVACard(isAIGenerated: true) {
                        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                            AIGeneratedBadge(isOnDevice: true)
                            Text(ragResponse.text).novaTextStyle(NOVATypography.body)
                            if !ragResponse.citations.isEmpty {
                                Divider()
                                Text("Trích dẫn xác thực:").novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                ForEach(ragResponse.citations) { cite in
                                    NOVABadge(cite.sourceTitle, systemImage: "doc.text", tint: NOVAColors.primaryAccent)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
    }

    // MARK: - Actions

    private func loadInitialData() {
        let convDesc = FetchDescriptor<AIConversation>(
            predicate: #Predicate<AIConversation> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\AIConversation.updatedAt, order: .reverse)]
        )
        conversations = (try? modelContext.fetch(convDesc)) ?? []
        if activeConversation == nil {
            activeConversation = conversations.first ?? createNewConversation()
        }

        let noteDesc = FetchDescriptor<NotePage>(
            predicate: #Predicate<NotePage> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\NotePage.updatedAt, order: .reverse)]
        )
        notes = (try? modelContext.fetch(noteDesc)) ?? []

        let pdfDesc = FetchDescriptor<DataLayer.PDFDocument>(
            predicate: #Predicate<DataLayer.PDFDocument> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\DataLayer.PDFDocument.updatedAt, order: .reverse)]
        )
        pdfs = (try? modelContext.fetch(pdfDesc)) ?? []

        let mindMapDesc = FetchDescriptor<AIStudyMaterial>(
            predicate: #Predicate<AIStudyMaterial> { $0.isSoftDeleted == false },
            sortBy: [SortDescriptor(\AIStudyMaterial.updatedAt, order: .reverse)]
        )
        if activeMindMapRoot == nil,
           let latest = (try? modelContext.fetch(mindMapDesc))?.first(where: { $0.kind == .mindMapJSON }),
           let data = latest.structuredPayloadJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(MindMapNode.self, from: data) {
            activeMindMapMaterial = latest
            activeMindMapRoot = decoded
        }
    }

    @discardableResult
    private func createNewConversation() -> AIConversation {
        let conv = AIConversation(title: "Hội thoại học tập", preferredLanguageCode: "vi", deviceID: deviceID)
        modelContext.insert(conv)
        try? modelContext.save()
        activeConversation = conv
        conversations.insert(conv, at: 0)
        return conv
    }

    private func sendMessage() {
        guard let conv = activeConversation ?? conversations.first else { return }
        let prompt = chatInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        chatInput = ""
        isWorking = true

        let citations: [AISourceCitation]
        if let srcID = selectedSourceID, !selectedSourceText.isEmpty {
            citations = [AISourceCitation(sourceEntityType: selectedSourceType, sourceEntityID: srcID, sourceTitle: selectedSourceTitle, excerpt: String(selectedSourceText.prefix(240)))]
        } else {
            citations = []
        }

        Task {
            let service = NOVAAIService(context: modelContext, deviceID: deviceID)
            _ = try? await service.sendTutorMessage(question: prompt, in: conv, complexity: complexity, citations: citations)
            await MainActor.run {
                isWorking = false
                loadInitialData()
            }
        }
    }

    private func runSummarize() {
        isWorking = true
        let cites = selectedSourceID.map { [AISourceCitation(sourceEntityType: selectedSourceType, sourceEntityID: $0, sourceTitle: selectedSourceTitle, excerpt: String(selectedSourceText.prefix(200)))] } ?? []
        Task {
            let service = NOVAAIService(context: modelContext, deviceID: deviceID)
            if let summary = try? await service.summarize(
                title: selectedSourceTitle,
                sourceText: selectedSourceText,
                sourceEntityType: selectedSourceType,
                sourceEntityID: selectedSourceID,
                citations: cites
            ) {
                await MainActor.run {
                    latestSummary = summary
                    statusMessage = "Đã tạo & lưu tóm tắt AI!"
                    isWorking = false
                }
            } else {
                await MainActor.run { isWorking = false }
            }
        }
    }

    private func runFlashcards() {
        let service = NOVAAIService(context: modelContext, deviceID: deviceID)
        draftFlashcards = service.generateFlashcardDrafts(from: selectedSourceText, topic: selectedSourceTitle)
        statusMessage = "Đã sinh \(draftFlashcards.count) thẻ nháp — bạn có thể sửa trước khi lưu!"
    }

    private func saveDraftFlashcards() {
        let service = NOVAAIService(context: modelContext, deviceID: deviceID)
        if let deck = try? service.saveApprovedFlashcards(draftFlashcards, deckTitle: "AI · \(selectedSourceTitle)") {
            draftFlashcards = []
            statusMessage = "Đã lưu bộ thẻ '\(deck.title)'!"
            router.navigate(to: .flashcardDeck(deck.id))
        }
    }

    private func runQuiz() {
        let service = NOVAAIService(context: modelContext, deviceID: deviceID)
        draftQuizQuestions = service.generateQuizDrafts(from: selectedSourceText, topic: selectedSourceTitle)
        statusMessage = "Đã tạo \(draftQuizQuestions.count) câu hỏi 4 định dạng!"
    }

    private func saveAndOpenQuiz() {
        let service = NOVAAIService(context: modelContext, deviceID: deviceID)
        if let quiz = try? service.saveGeneratedQuiz(title: "Quiz AI · \(selectedSourceTitle)", drafts: draftQuizQuestions) {
            draftQuizQuestions = []
            router.navigate(to: .quizDetail(quiz.id))
        }
    }

    private func runMindMap() {
        let service = NOVAAIService(context: modelContext, deviceID: deviceID)
        if let result = try? service.generateMindMap(from: selectedSourceText, rootTitle: selectedSourceTitle) {
            activeMindMapRoot = result.root
            activeMindMapMaterial = result.material
            activeTab = .mindMap
            statusMessage = "Đã dựng Sơ đồ tư duy!"
        }
    }

    private func addMindMapBranch() {
        guard var root = activeMindMapRoot else { return }
        let title = newBranchTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        root.children.append(MindMapNode(title: title, colorHex: "#6C5CE7"))
        activeMindMapRoot = root
        newBranchTitle = ""
        if let material = activeMindMapMaterial {
            let service = NOVAAIService(context: modelContext, deviceID: deviceID)
            try? service.saveMindMap(root, to: material)
        }
    }

    private func runStudyPlan() {
        let service = NOVAAIService(context: modelContext, deviceID: deviceID)
        let lines = selectedSourceText.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if let schedule = try? service.generateStudyPlan(goalTitle: selectedSourceTitle, topics: Array(lines.prefix(5)), days: 7) {
            statusMessage = "Đã tạo kế hoạch '\(schedule.title)' trong mục Kế hoạch!"
        }
    }

    private func runRewrite() {
        isWorking = true
        Task {
            let service = NOVAAIService(context: modelContext, deviceID: deviceID)
            if let res = try? await service.improveWriting(selectedSourceText) {
                await MainActor.run {
                    selectedSourceText = res.text
                    statusMessage = "Đã cải thiện cấu trúc ghi chú!"
                    isWorking = false
                }
            } else {
                await MainActor.run { isWorking = false }
            }
        }
    }

    private func runKnowledgeSearch() {
        isWorking = true
        Task {
            let service = NOVAAIService(context: modelContext, deviceID: deviceID)
            if let res = try? await service.knowledgeSearch(query: ragQuery) {
                await MainActor.run {
                    ragResponse = res
                    isWorking = false
                }
            } else {
                await MainActor.run { isWorking = false }
            }
        }
    }
}

/// Visual hierarchical Mind Map renderer displaying root node, curved connectors, and color-coded branches.
private struct MindMapTreeCanvasView: View {
    let root: MindMapNode

    var body: some View {
        VStack(alignment: .leading, spacing: NOVASpacing.md) {
            HStack {
                Text(root.title)
                    .font(NOVATypography.cardTitle)
                    .foregroundStyle(.white)
                    .padding(.horizontal, NOVASpacing.md)
                    .padding(.vertical, NOVASpacing.xs + 2)
                    .background(Capsule().fill(NOVAColors.primaryGradient))
                Spacer()
            }

            VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                ForEach(root.children) { branch in
                    HStack(alignment: .top, spacing: NOVASpacing.sm) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: branch.colorHex))
                            .frame(width: 4)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(branch.title)
                                .novaTextStyle(NOVATypography.cardTitle)
                                .padding(.horizontal, NOVASpacing.sm)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                                        .fill(NOVAColors.pastelSurface(for: branch.colorHex))
                                )

                            if !branch.children.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(branch.children) { leaf in
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(Color(hex: branch.colorHex))
                                                .frame(width: 6, height: 6)
                                            Text(leaf.title)
                                                .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                                        }
                                        .padding(.leading, NOVASpacing.sm)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.leading, NOVASpacing.sm)
        }
    }
}
