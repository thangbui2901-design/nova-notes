import Foundation
import AppCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// On-device Apple Foundation Models provider (iOS 26 / macOS 26 Apple Intelligence).
public final class OnDeviceFoundationModelsProvider: AIProvider {
    public let kind: AIProviderKind = .onDeviceFoundationModels
    public let modelIdentifier: String = "apple.foundation-models.on-device"

    public init() {}

    public func isAvailable() async -> Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    public func generate(request: AIGenerationRequest, consentPolicy: AIConsentPolicy) async throws -> AIGenerationResponse {
        try consentPolicy.validateExecution(for: .onDeviceFoundationModels)
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            guard SystemLanguageModel.default.isAvailable else {
                throw NOVAError.aiUnavailable(reason: "Apple Foundation Models chưa sẵn sàng trên thiết bị này.")
            }
            let session = LanguageModelSession(instructions: request.systemInstruction)
            let response = try await session.respond(to: request.prompt)
            return AIGenerationResponse(
                text: response.content,
                providerKind: .onDeviceFoundationModels,
                modelIdentifier: modelIdentifier,
                citations: request.groundedSources
            )
        }
        #endif
        throw NOVAError.aiUnavailable(reason: "Thiết bị chưa hỗ trợ Foundation Models (yêu cầu iOS 26+).")
    }
}

/// Optional user-configured external OpenAI-compatible provider gated strictly behind explicit consent & Keychain credentials.
public final class ExternalConfiguredAIProvider: AIProvider {
    public let kind: AIProviderKind = .externalCloudProvider
    public let endpointURLString: String
    public let apiKey: String
    public let modelIdentifier: String

    public init(endpointURLString: String, apiKey: String, modelIdentifier: String = "gpt-4o-mini") {
        self.endpointURLString = endpointURLString
        self.apiKey = apiKey
        self.modelIdentifier = modelIdentifier
    }

    public static func fromKeychain() -> ExternalConfiguredAIProvider? {
        guard let endpoint = KeychainCredentialStore.load(account: KeychainCredentialStore.endpointAccount),
              let apiKey = KeychainCredentialStore.load(account: KeychainCredentialStore.apiKeyAccount),
              !endpoint.isEmpty, !apiKey.isEmpty else {
            return nil
        }
        let model = KeychainCredentialStore.load(account: KeychainCredentialStore.modelAccount) ?? "gpt-4o-mini"
        return ExternalConfiguredAIProvider(endpointURLString: endpoint, apiKey: apiKey, modelIdentifier: model)
    }

    public func isAvailable() async -> Bool {
        !endpointURLString.isEmpty && !apiKey.isEmpty && URL(string: endpointURLString) != nil
    }

    public func generate(request: AIGenerationRequest, consentPolicy: AIConsentPolicy) async throws -> AIGenerationResponse {
        // Mandatory privacy gate: never transmit private notes or PDFs without explicit consent.
        try consentPolicy.validateExecution(for: .externalCloudProvider)
        guard let url = URL(string: endpointURLString), !apiKey.isEmpty else {
            throw NOVAError.aiProviderNotConfigured
        }

        struct ChatPayload: Encodable {
            struct Message: Encodable {
                let role: String
                let content: String
            }
            let model: String
            let messages: [Message]
            let temperature: Double
        }

        struct ChatResult: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable {
                    let content: String
                }
                let message: Message
            }
            let choices: [Choice]
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.timeoutInterval = 45

        let payload = ChatPayload(
            model: modelIdentifier,
            messages: [
                .init(role: "system", content: request.systemInstruction),
                .init(role: "user", content: request.prompt)
            ],
            temperature: 0.3
        )
        urlRequest.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NOVAError.aiUnavailable(reason: "External AI HTTP \(http.statusCode)")
        }

        let decoded = try JSONDecoder().decode(ChatResult.self, from: data)
        let content = decoded.choices.first?.message.content ?? ""
        return AIGenerationResponse(
            text: content,
            providerKind: .externalCloudProvider,
            modelIdentifier: modelIdentifier,
            citations: request.groundedSources
        )
    }
}

/// Privacy-preserving deterministic on-device extractive learning assistant fallback.
/// Works 100% offline with zero data leaving the device and preserves authentic citations.
public final class LocalOfflineStudyProvider: AIProvider {
    public let kind: AIProviderKind = .onDeviceFoundationModels
    public let modelIdentifier: String = "nova.local-extractive.v2"

    public init() {}

    public func isAvailable() async -> Bool { true }

    public func generate(request: AIGenerationRequest, consentPolicy: AIConsentPolicy) async throws -> AIGenerationResponse {
        try consentPolicy.validateExecution(for: .onDeviceFoundationModels)

        let sourceBlock = request.groundedSources.isEmpty
            ? "Không có tài liệu đính kèm — câu trả lời dựa trên nội dung bạn vừa nhập."
            : "Nguồn tham chiếu xác thực:\n" + request.groundedSources.map { src in
                let pagePart = src.pageNumber.map { " (Trang \($0))" } ?? ""
                return "• \(src.sourceTitle)\(pagePart): \"\(String(src.excerpt.prefix(110)))\""
            }.joined(separator: "\n")

        let sentences = extractKeySentences(from: request.prompt, limit: 6)
        let bullets = sentences.map { "• \($0)" }.joined(separator: "\n")

        let text: String
        switch request.taskIdentifier {
        case "summarize":
            text = """
            ### Tóm tắt trọng tâm (Xử lý cục bộ trên thiết bị)
            \(bullets.isEmpty ? "• Chưa đủ văn bản để tóm tắt chi tiết." : bullets)

            ---
            \(sourceBlock)
            """
        case "rewrite":
            text = """
            ### Bản ghi chú đã tái cấu trúc
            \(bullets.isEmpty ? request.prompt : bullets)

            > Mẹo ôn tập: Chia mỗi gạch đầu dòng thành 1 thẻ Flashcard để ghi nhớ lâu hơn.
            """
        default:
            text = """
            ### Giải thích từng bước (NOVA Local Study Engine)
            1. **Trọng tâm vấn đề:** \(sentences.first ?? request.prompt)
            2. **Các ý chính rút trích từ tài liệu của bạn:**
            \(bullets.isEmpty ? "• Hãy đính kèm hoặc chọn thêm ghi chú / PDF để NOVA đối chiếu sâu hơn." : bullets)
            3. **Gợi ý bước tiếp theo:** Tạo Flashcard hoặc làm nhanh bài Quiz 4 câu để kiểm tra mức độ hiểu.

            ---
            \(sourceBlock)
            """
        }

        return AIGenerationResponse(
            text: text,
            providerKind: .onDeviceFoundationModels,
            modelIdentifier: modelIdentifier,
            citations: request.groundedSources
        )
    }

    public func extractKeySentences(from text: String, limit: Int = 6) -> [String] {
        let cleaned = text.replacingOccurrences(of: "\r\n", with: "\n")
        let rawSegments = cleaned.components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 16 }
        var seen = Set<String>()
        var unique: [String] = []
        for seg in rawSegments {
            let key = seg.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                unique.append(seg)
            }
            if unique.count >= limit { break }
        }
        return unique
    }
}
