import Foundation
import SwiftData
import AppCore
import DataLayer
import SearchEngine
import StudyEngine

public enum ExplanationComplexity: String, CaseIterable, Identifiable, Sendable {
    case simple = "Đơn giản"
    case balanced = "Chi tiết từng bước"
    case advanced = "Chuyên sâu"

    public var id: String { rawValue }
}

public struct DraftFlashcard: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var front: String
    public var back: String
    public var hint: String
    public var topic: String

    public init(id: UUID = UUID(), front: String, back: String, hint: String = "", topic: String = "") {
        self.id = id
        self.front = front
        self.back = back
        self.hint = hint
        self.topic = topic
    }
}

public struct DraftQuizQuestion: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var type: QuizQuestionType
    public var prompt: String
    public var choices: [String]
    public var correctAnswer: String
    public var explanation: String

    public init(
        id: UUID = UUID(),
        type: QuizQuestionType,
        prompt: String,
        choices: [String],
        correctAnswer: String,
        explanation: String
    ) {
        self.id = id
        self.type = type
        self.prompt = prompt
        self.choices = choices
        self.correctAnswer = correctAnswer
        self.explanation = explanation
    }
}

public struct MindMapNode: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public var colorHex: String
    public var children: [MindMapNode]

    public init(id: UUID = UUID(), title: String, colorHex: String = "#6C5CE7", children: [MindMapNode] = []) {
        self.id = id
        self.title = title
        self.colorHex = colorHex
        self.children = children
    }
}

/// Centralized NOVA AI coordinator orchestrating all 8 AI learning capabilities with strict privacy & grounding.
@MainActor
public final class NOVAAIService {
    private let context: ModelContext
    private let deviceID: String
    private let onDeviceProvider: AIProvider
    private let localFallbackProvider: LocalOfflineStudyProvider
    private let externalProvider: AIProvider?

    public init(
        context: ModelContext,
        deviceID: String,
        onDeviceProvider: AIProvider = OnDeviceFoundationModelsProvider(),
        localFallbackProvider: LocalOfflineStudyProvider = LocalOfflineStudyProvider(),
        externalProvider: AIProvider? = nil
    ) {
        self.context = context
        self.deviceID = deviceID
        self.onDeviceProvider = onDeviceProvider
        self.localFallbackProvider = localFallbackProvider
        self.externalProvider = externalProvider ?? ExternalConfiguredAIProvider.fromKeychain()
    }

    public func currentConsentPolicy() -> AIConsentPolicy {
        let descriptor = FetchDescriptor<AppSettings>(
            predicate: #Predicate<AppSettings> { $0.isSoftDeleted == false }
        )
        guard let settings = try? context.fetch(descriptor).first else {
            return AIConsentPolicy()
        }
        return AIConsentPolicy(
            allowExternalCloudAI: settings.externalAIConsentGranted,
            allowedExternalProviderName: settings.externalAIProviderName.isEmpty ? nil : settings.externalAIProviderName,
            consentedAt: settings.externalAIConsentDate
        )
    }

    private func resolveActiveProvider(preferOnDevice: Bool, policy: AIConsentPolicy) async -> AIProvider {
        if preferOnDevice && (await onDeviceProvider.isAvailable()) {
            return onDeviceProvider
        }
        if let externalProvider, policy.allowExternalCloudAI, policy.consentedAt != nil, await externalProvider.isAvailable() {
            return externalProvider
        }
        if await onDeviceProvider.isAvailable() {
            return onDeviceProvider
        }
        return localFallbackProvider
    }

    // MARK: - A. AI Summarizer

    @discardableResult
    public func summarize(
        title: String,
        sourceText: String,
        sourceEntityType: String,
        sourceEntityID: UUID?,
        citations: [AISourceCitation]
    ) async throws -> AISummary {
        let policy = currentConsentPolicy()
        let provider = await resolveActiveProvider(preferOnDevice: true, policy: policy)
        let request = AIGenerationRequest(
            taskIdentifier: "summarize",
            systemInstruction: "Bạn là NOVA AI. Tóm tắt rõ ràng theo cấu trúc ý chính, trích xuất khái niệm cốt lõi và ghi chú ôn tập bằng tiếng Việt. Chỉ dùng thông tin từ tài liệu gốc, không bịa nguồn.",
            prompt: sourceText,
            groundedSources: citations,
            preferredLanguageCode: "vi"
        )
        let response = try await provider.generate(request: request, consentPolicy: policy)

        let summary = AISummary(
            title: "Tóm tắt: \(title)",
            summaryMarkdown: response.text,
            sourceEntityType: sourceEntityType,
            sourceEntityID: sourceEntityID,
            modelIdentifier: response.modelIdentifier,
            deviceID: deviceID
        )
        context.insert(summary)

        for cite in citations {
            let ref = AISourceReference(
                sourceEntityType: cite.sourceEntityType,
                sourceEntityID: cite.sourceEntityID,
                sourceTitle: cite.sourceTitle,
                pageNumber: cite.pageNumber,
                excerpt: cite.excerpt,
                deviceID: deviceID
            )
            context.insert(ref)
            ref.summary = summary
            ref.summaryID = summary.id
        }
        try context.save()
        return summary
    }

    // MARK: - B. AI Tutor

    @discardableResult
    public func sendTutorMessage(
        question: String,
        in conversation: AIConversation,
        complexity: ExplanationComplexity = .balanced,
        citations: [AISourceCitation] = []
    ) async throws -> AIMessage {
        let existingCount = (conversation.messages ?? []).filter { !$0.isSoftDeleted }.count

        let userMsg = AIMessage(
            role: .user,
            content: question,
            orderIndex: existingCount,
            deviceID: deviceID
        )
        context.insert(userMsg)
        userMsg.conversation = conversation
        userMsg.conversationID = conversation.id

        let policy = currentConsentPolicy()
        let provider = await resolveActiveProvider(preferOnDevice: true, policy: policy)

        let contextText = citations.map { "[\($0.sourceTitle)]: \($0.excerpt)" }.joined(separator: "\n")
        let fullPrompt = contextText.isEmpty ? question : "Tài liệu tham khảo:\n\(contextText)\n\nCâu hỏi của người học:\n\(question)"
        let request = AIGenerationRequest(
            taskIdentifier: "tutor",
            systemInstruction: "Bạn là gia sư NOVA AI. Giải thích ở mức độ '\(complexity.rawValue)', có ví dụ cụ thể từng bước và bám sát tài liệu gốc.",
            prompt: fullPrompt,
            groundedSources: citations,
            preferredLanguageCode: conversation.preferredLanguageCode
        )

        let response = try await provider.generate(request: request, consentPolicy: policy)
        let aiMsg = AIMessage(
            role: .assistant,
            content: response.text,
            orderIndex: existingCount + 1,
            modelIdentifier: response.modelIdentifier,
            deviceID: deviceID
        )
        context.insert(aiMsg)
        aiMsg.conversation = conversation
        aiMsg.conversationID = conversation.id

        for cite in response.citations {
            let ref = AISourceReference(
                sourceEntityType: cite.sourceEntityType,
                sourceEntityID: cite.sourceEntityID,
                sourceTitle: cite.sourceTitle,
                pageNumber: cite.pageNumber,
                excerpt: cite.excerpt,
                deviceID: deviceID
            )
            context.insert(ref)
            ref.message = aiMsg
            ref.messageID = aiMsg.id
            ref.conversation = conversation
            ref.conversationID = conversation.id
        }

        conversation.touch(deviceID: deviceID)
        try context.save()
        return aiMsg
    }

    // MARK: - C. AI Flashcard Generator (Editable before save)

    public func generateFlashcardDrafts(from sourceText: String, topic: String, maxCards: Int = 6) -> [DraftFlashcard] {
        let sentences = localFallbackProvider.extractKeySentences(from: sourceText, limit: maxCards)
        if sentences.isEmpty {
            return [
                DraftFlashcard(
                    front: "Khái niệm cốt lõi của \(topic) là gì?",
                    back: sourceText.trimmingCharacters(in: .whitespacesAndNewlines),
                    hint: "Xem lại ghi chú gốc về \(topic)",
                    topic: topic
                )
            ]
        }

        return sentences.enumerated().map { idx, sentence in
            if let colonRange = sentence.range(of: ":") {
                let concept = String(sentence[..<colonRange.lowerBound]).trimmingCharacters(in: .whitespaces)
                let definition = String(sentence[colonRange.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !concept.isEmpty && !definition.isEmpty {
                    return DraftFlashcard(
                        front: "\(concept) là gì?",
                        back: definition,
                        hint: "Chủ đề: \(topic)",
                        topic: topic
                    )
                }
            }
            return DraftFlashcard(
                front: "Trình bày ý trọng tâm #\(idx + 1) về \(topic)?",
                back: sentence,
                hint: "Liên quan đến \(topic)",
                topic: topic
            )
        }
    }

    @discardableResult
    public func saveApprovedFlashcards(
        _ drafts: [DraftFlashcard],
        deckTitle: String,
        subject: Subject? = nil
    ) throws -> FlashcardDeck {
        let repo = StudyRepository(context: context, deviceID: deviceID)
        let deck = try repo.createDeck(
            title: deckTitle,
            detail: "Tạo bởi NOVA AI và đã được bạn duyệt",
            colorHex: "#7C3AED",
            isAIGenerated: true,
            subject: subject
        )
        for draft in drafts where !draft.front.isEmpty && !draft.back.isEmpty {
            _ = try repo.createFlashcard(
                front: draft.front,
                back: draft.back,
                hint: draft.hint,
                topicTag: draft.topic,
                isAIGenerated: true,
                in: deck
            )
        }
        return deck
    }

    // MARK: - D. AI Quiz Generator

    public func generateQuizDrafts(from sourceText: String, topic: String) -> [DraftQuizQuestion] {
        let sentences = localFallbackProvider.extractKeySentences(from: sourceText, limit: 4)
        let baseFacts = sentences.isEmpty ? [sourceText.isEmpty ? "Kiến thức nền tảng về \(topic)" : sourceText] : sentences
        var drafts: [DraftQuizQuestion] = []

        if let s0 = baseFacts.first {
            drafts.append(DraftQuizQuestion(
                type: .multipleChoice,
                prompt: "Phát biểu nào sau đây phản ánh đúng nhất nội dung về \(topic)?",
                choices: [
                    s0,
                    "Nội dung không liên quan đến \(topic)",
                    "Kết luận ngược lại với tài liệu gốc",
                    "Chưa có cơ sở trong tài liệu"
                ],
                correctAnswer: s0,
                explanation: "Trích trực tiếp từ tài liệu gốc của bạn."
            ))
        }

        let s1 = baseFacts.count > 1 ? baseFacts[1] : baseFacts[0]
        drafts.append(DraftQuizQuestion(
            type: .trueFalse,
            prompt: "Đúng hay Sai: \"\(s1)\"",
            choices: ["Đúng", "Sai"],
            correctAnswer: "Đúng",
            explanation: "Nội dung này được xác nhận trong ghi chú của bạn."
        ))

        let s2 = baseFacts.count > 2 ? baseFacts[2] : baseFacts[0]
        let words = s2.split(separator: " ").map(String.init)
        let targetWord = words.first(where: { $0.count >= 5 }) ?? topic
        let blanked = s2.replacingOccurrences(of: targetWord, with: "_____")
        drafts.append(DraftQuizQuestion(
            type: .fillInTheBlank,
            prompt: "Điền từ còn thiếu: \(blanked)",
            choices: [],
            correctAnswer: targetWord,
            explanation: "Câu đầy đủ: \(s2)"
        ))

        let s3 = baseFacts.count > 3 ? baseFacts[3] : baseFacts[0]
        drafts.append(DraftQuizQuestion(
            type: .shortAnswer,
            prompt: "Tóm tắt ngắn gọn ý nghĩa của kiến thức trọng tâm về \(topic):",
            choices: [],
            correctAnswer: s3,
            explanation: "Gợi ý đáp án từ tài liệu: \(s3)"
        ))

        return drafts
    }

    @discardableResult
    public func saveGeneratedQuiz(title: String, drafts: [DraftQuizQuestion], subject: Subject? = nil) throws -> Quiz {
        let repo = StudyRepository(context: context, deviceID: deviceID)
        let quiz = try repo.createQuiz(
            title: title,
            topicDescription: "Bài kiểm tra sinh bởi NOVA AI",
            timeLimitMinutes: max(5, drafts.count * 2),
            isAIGenerated: true,
            subject: subject
        )
        for q in drafts {
            _ = try repo.addQuestion(
                to: quiz,
                type: q.type,
                prompt: q.prompt,
                choices: q.choices,
                correctAnswer: q.correctAnswer,
                explanation: q.explanation
            )
        }
        return quiz
    }

    // MARK: - E. AI Mind Map

    public func generateMindMap(from sourceText: String, rootTitle: String) throws -> (root: MindMapNode, material: AIStudyMaterial) {
        let sentences = localFallbackProvider.extractKeySentences(from: sourceText, limit: 6)
        let branchColors = ["#3B82F6", "#10B981", "#F59E0B", "#EC4899", "#8B5CF6", "#06B6D4"]

        let children: [MindMapNode]
        if sentences.isEmpty {
            children = [
                MindMapNode(title: "Khái niệm chính", colorHex: branchColors[0]),
                MindMapNode(title: "Ví dụ minh hoạ", colorHex: branchColors[1]),
                MindMapNode(title: "Câu hỏi ôn tập", colorHex: branchColors[2])
            ]
        } else {
            children = sentences.enumerated().map { idx, sentence in
                let parts = sentence.components(separatedBy: CharacterSet(charactersIn: ":;,"))
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                let head = String((parts.first ?? sentence).prefix(48))
                let leaves = parts.dropFirst().prefix(3).map {
                    MindMapNode(title: String($0.prefix(54)), colorHex: branchColors[idx % branchColors.count])
                }
                return MindMapNode(title: head, colorHex: branchColors[idx % branchColors.count], children: Array(leaves))
            }
        }

        let root = MindMapNode(title: rootTitle, colorHex: "#6C5CE7", children: children)
        let jsonData = (try? JSONEncoder().encode(root)) ?? Data("{}".utf8)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"

        let material = AIStudyMaterial(
            kind: .mindMapJSON,
            title: "Sơ đồ tư duy: \(rootTitle)",
            payloadText: sourceText,
            structuredPayloadJSON: jsonString,
            modelIdentifier: localFallbackProvider.modelIdentifier,
            deviceID: deviceID
        )
        context.insert(material)
        try context.save()
        return (root, material)
    }

    public func saveMindMap(_ root: MindMapNode, to material: AIStudyMaterial) throws {
        if let data = try? JSONEncoder().encode(root),
           let json = String(data: data, encoding: .utf8) {
            material.structuredPayloadJSON = json
            material.touch(deviceID: deviceID)
            try context.save()
        }
    }

    // MARK: - F. AI Study Planner

    @discardableResult
    public func generateStudyPlan(goalTitle: String, topics: [String], days: Int = 7) throws -> StudySchedule {
        let now = Date()
        let endDate = Calendar.current.date(byAdding: .day, value: max(1, days), to: now) ?? now
        let schedule = StudySchedule(
            title: "Lộ trình AI: \(goalTitle)",
            startDate: now,
            endDate: endDate,
            weeklyTargetMinutes: max(120, topics.count * 45),
            isAIGenerated: true,
            deviceID: deviceID
        )
        context.insert(schedule)

        let repo = StudyRepository(context: context, deviceID: deviceID)
        let cleanTopics = topics.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let items = cleanTopics.isEmpty ? ["Tổng ôn lý thuyết \(goalTitle)", "Luyện Flashcard SM-2", "Làm bài kiểm tra thử"] : cleanTopics

        for (index, topic) in items.enumerated() {
            let dayOffset = (index * max(1, days)) / max(1, items.count)
            let due = Calendar.current.date(byAdding: .day, value: dayOffset, to: now)
            _ = try repo.createTask(
                title: "Ôn tập: \(topic)",
                notes: "Lập lịch bởi NOVA AI trong kế hoạch '\(goalTitle)'",
                dueDate: due,
                estimatedMinutes: 35,
                priority: index == 0 ? .high : .medium,
                isAIGenerated: true,
                schedule: schedule
            )
        }
        try context.save()
        return schedule
    }

    // MARK: - G. AI Knowledge Search (Source-Grounded Local RAG)

    public func knowledgeSearch(query: String) async throws -> AIGenerationResponse {
        let searchService = LocalSearchService(context: context)
        let hits = try searchService.search(query: query, category: .all, limit: 6)

        let citations = hits.map { hit in
            AISourceCitation(
                sourceEntityType: hit.category.title,
                sourceEntityID: hit.entityID,
                sourceTitle: hit.title,
                excerpt: hit.matchedSnippet
            )
        }

        let policy = currentConsentPolicy()
        let provider = await resolveActiveProvider(preferOnDevice: true, policy: policy)
        let prompt = hits.isEmpty
            ? "Không tìm thấy ghi chú hoặc PDF nào khớp với từ khoá '\(query)'."
            : "Câu hỏi: \(query)\n\nCác trích đoạn tìm được:\n" + citations.map { "- [\($0.sourceTitle)] \($0.excerpt)" }.joined(separator: "\n")

        let request = AIGenerationRequest(
            taskIdentifier: "knowledge_search",
            systemInstruction: "Trả lời câu hỏi chỉ dựa trên các trích đoạn tri thức cá nhân bên dưới và luôn nêu rõ nguồn. Không bao giờ bịa nguồn.",
            prompt: prompt,
            groundedSources: citations,
            preferredLanguageCode: "vi"
        )
        return try await provider.generate(request: request, consentPolicy: policy)
    }

    // MARK: - H. AI Writing Assistant

    public func improveWriting(_ rawText: String) async throws -> AIGenerationResponse {
        let policy = currentConsentPolicy()
        let provider = await resolveActiveProvider(preferOnDevice: true, policy: policy)
        let request = AIGenerationRequest(
            taskIdentifier: "rewrite",
            systemInstruction: "Chuyển đoạn ghi chú dài thành ghi chú có cấu trúc tiêu đề, gạch đầu dòng rõ ràng, dễ học và bổ sung ví dụ minh hoạ.",
            prompt: rawText,
            preferredLanguageCode: "vi"
        )
        return try await provider.generate(request: request, consentPolicy: policy)
    }
}
