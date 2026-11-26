import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import StudyEngine

/// Flashcard decks home, deck manager, and SM-2 Spaced Repetition review session.
public struct FlashcardsHomeView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let deviceID: String

    @State private var decks: [FlashcardDeck] = []
    @State private var isCreatingDeck = false
    @State private var newDeckTitle = ""
    @State private var newDeckDetail = ""
    @State private var newDeckColorHex = "#10B981"

    public init(router: NavigationRouter, deviceID: String) {
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                summaryBanner

                if decks.isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "rectangle.stack.badge.plus",
                        title: "Chưa có bộ Flashcard",
                        message: "Tạo bộ thẻ ghi nhớ mới hoặc dùng NOVA AI tự động sinh thẻ từ ghi chú và PDF của bạn.",
                        actionTitle: "Tạo bộ thẻ đầu tiên"
                    ) {
                        isCreatingDeck = true
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                        ForEach(decks, id: \.id) { deck in
                            deckCard(deck)
                        }
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
        .navigationTitle("Flashcards · Ôn tập SM-2")
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreatingDeck = true
                } label: {
                    Label("Bộ thẻ mới", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isCreatingDeck) {
            NavigationStack {
                Form {
                    SwiftUI.Section("Bộ Flashcard mới") {
                        TextField("Tên bộ thẻ (vd: Từ vựng IELTS, Công thức Giải tích)", text: $newDeckTitle)
                        TextField("Mô tả ngắn (tuỳ chọn)", text: $newDeckDetail)
                    }
                }
                .navigationTitle("Tạo bộ thẻ")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Huỷ") { isCreatingDeck = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Tạo") {
                            let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                            _ = try? repo.createDeck(title: newDeckTitle, detail: newDeckDetail, colorHex: newDeckColorHex)
                            newDeckTitle = ""
                            newDeckDetail = ""
                            isCreatingDeck = false
                            reload()
                        }
                        .disabled(newDeckTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    private var summaryBanner: some View {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        let totalDue = decks.reduce(0) { $0 + repo.dueCards(in: $1).count }
        let totalCards = decks.reduce(0) { $0 + ($1.flashcards ?? []).filter { !$0.isSoftDeleted }.count }

        return NOVACard(background: NOVAColors.pastelMint) {
            HStack(spacing: NOVASpacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lặp lại ngắt quãng (SM-2)")
                        .novaTextStyle(NOVATypography.cardTitle)
                    Text("\(totalDue) thẻ đến hạn ôn hôm nay · Tổng cộng \(totalCards) thẻ")
                        .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                }
                Spacer()
                if let firstDueDeck = decks.first(where: { !repo.dueCards(in: $0).isEmpty }) {
                    Button("Ôn ngay") {
                        router.navigate(to: .flashcardReview(firstDueDeck.id))
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .primary))
                }
            }
        }
    }

    private func deckCard(_ deck: FlashcardDeck) -> some View {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        let dueCount = repo.dueCards(in: deck).count
        let totalCount = (deck.flashcards ?? []).filter { !$0.isSoftDeleted }.count
        let tint = Color(hex: deck.colorHex)

        return Button {
            router.navigate(to: .flashcardDeck(deck.id))
        } label: {
            NOVACard(background: NOVAColors.pastelSurface(for: deck.colorHex)) {
                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                    HStack {
                        Image(systemName: "rectangle.stack.fill")
                            .foregroundStyle(tint)
                        if deck.isAIGenerated {
                            AIGeneratedBadge()
                        }
                        Spacer()
                        NOVABadge("\(dueCount) cần ôn", tint: dueCount > 0 ? NOVAColors.reviewAmber : NOVAColors.masterySage)
                    }

                    Text(deck.title)
                        .novaTextStyle(NOVATypography.cardTitle)
                        .lineLimit(2)

                    if !deck.detail.isEmpty {
                        Text(deck.detail)
                            .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                            .lineLimit(1)
                    }

                    HStack {
                        Text("\(totalCount) thẻ")
                            .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                        Spacer()
                        if dueCount > 0 {
                            Button("Bắt đầu ôn") {
                                router.navigate(to: .flashcardReview(deck.id))
                            }
                            .font(NOVATypography.caption)
                            .foregroundStyle(NOVAColors.primaryAccent)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                try? repo.softDelete(deck)
                reload()
            } label: {
                Label("Xoá bộ thẻ", systemImage: "trash")
            }
        }
    }

    private func reload() {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        decks = (try? repo.fetchDecks()) ?? []
    }
}

public struct FlashcardDeckDetailView: View {
    @Environment(\.modelContext) private var modelContext
    private let deckID: UUID
    private let router: NavigationRouter
    private let deviceID: String

    @State private var deck: FlashcardDeck?
    @State private var cards: [Flashcard] = []
    @State private var isAddingCard = false
    @State private var frontText = ""
    @State private var backText = ""
    @State private var hintText = ""

    public init(deckID: UUID, router: NavigationRouter, deviceID: String) {
        self.deckID = deckID
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let deck {
                ScrollView {
                    VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                        NOVACard(background: NOVAColors.pastelLavender) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(deck.title).novaTextStyle(NOVATypography.sectionTitle)
                                    Text("\(cards.count) thẻ trong bộ này")
                                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                }
                                Spacer()
                                Button("Ôn tập SM-2") {
                                    router.navigate(to: .flashcardReview(deck.id))
                                }
                                .buttonStyle(NOVAButtonStyle(variant: .primary))
                                .disabled(cards.isEmpty)
                            }
                        }

                        if cards.isEmpty {
                            NOVAEmptyStateView(
                                systemImage: "plus.rectangle.on.rectangle",
                                title: "Bộ thẻ chưa có câu hỏi",
                                message: "Thêm thẻ hỏi–đáp đầu tiên để bắt đầu lịch ôn tập lặp lại ngắt quãng.",
                                actionTitle: "Thêm thẻ mới"
                            ) {
                                isAddingCard = true
                            }
                        } else {
                            VStack(spacing: NOVASpacing.sm) {
                                ForEach(cards, id: \.id) { card in
                                    NOVACard(padding: NOVASpacing.sm) {
                                        VStack(alignment: .leading, spacing: 6) {
                                            HStack {
                                                Text(card.frontText).novaTextStyle(NOVATypography.cardTitle)
                                                Spacer()
                                                NOVABadge("Khoảng \(card.intervalDays) ngày", tint: NOVAColors.focusTeal)
                                            }
                                            Text(card.backText)
                                                .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, NOVASpacing.lg)
                    .novaAdaptiveContainer()
                }
                .navigationTitle(deck.title)
            } else {
                NOVAEmptyStateView(systemImage: "rectangle.stack", title: "Không tìm thấy bộ thẻ", message: "Bộ thẻ đã bị xoá.")
            }
        }
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isAddingCard = true
                } label: {
                    Label("Thêm thẻ", systemImage: "plus")
                }
                .disabled(deck == nil)
            }
        }
        .sheet(isPresented: $isAddingCard) {
            NavigationStack {
                Form {
                    SwiftUI.Section("Nội dung thẻ") {
                        TextField("Mặt trước (Câu hỏi / Khái niệm)", text: $frontText, axis: .vertical)
                        TextField("Mặt sau (Đáp án / Giải thích)", text: $backText, axis: .vertical)
                        TextField("Gợi ý (tuỳ chọn)", text: $hintText)
                    }
                }
                .navigationTitle("Thêm Flashcard")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Huỷ") { isAddingCard = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Lưu") {
                            if let deck {
                                let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                                _ = try? repo.createFlashcard(front: frontText, back: backText, hint: hintText, in: deck)
                                frontText = ""
                                backText = ""
                                hintText = ""
                                isAddingCard = false
                                reload()
                            }
                        }
                        .disabled(frontText.isEmpty || backText.isEmpty)
                    }
                }
            }
        }
    }

    private func reload() {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        deck = try? repo.fetchDeck(by: deckID)
        cards = (deck?.flashcards ?? []).filter { !$0.isSoftDeleted }.sorted { $0.createdAt > $1.createdAt }
    }
}

public struct FlashcardReviewSessionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    private let deckID: UUID
    private let deviceID: String

    @State private var queue: [Flashcard] = []
    @State private var currentIndex: Int = 0
    @State private var isFlipped: Bool = false
    @State private var showHint: Bool = false
    @State private var cardStartTime: Date = Date()
    @State private var reviewedCount: Int = 0

    public init(deckID: UUID, deviceID: String) {
        self.deckID = deckID
        self.deviceID = deviceID
    }

    public var body: some View {
        VStack(spacing: NOVASpacing.lg) {
            if queue.isEmpty || currentIndex >= queue.count {
                NOVAEmptyStateView(
                    systemImage: "checkmark.seal.fill",
                    title: "Hoàn thành phiên ôn tập!",
                    message: reviewedCount > 0
                        ? "Bạn đã ôn xong \(reviewedCount) thẻ. Lịch SM-2 đã được cập nhật tự động."
                        : "Tuyệt vời! Hiện không có thẻ nào đến hạn ôn trong bộ này.",
                    actionTitle: "Quay lại"
                ) {
                    dismiss()
                }
            } else {
                let card = queue[currentIndex]

                ProgressView(value: Double(currentIndex), total: Double(queue.count))
                    .tint(NOVAColors.primaryAccent)
                    .padding(.horizontal, NOVASpacing.lg)

                Text("Thẻ \(currentIndex + 1) / \(queue.count)")
                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)

                NOVACard(padding: NOVASpacing.xl) {
                    VStack(spacing: NOVASpacing.md) {
                        HStack {
                            NOVABadge(isFlipped ? "Đáp án" : "Câu hỏi", tint: isFlipped ? NOVAColors.masterySage : NOVAColors.primaryAccent)
                            Spacer()
                            if !card.hintText.isEmpty && !isFlipped {
                                Button(showHint ? "Ẩn gợi ý" : "Gợi ý") {
                                    showHint.toggle()
                                }
                                .font(NOVATypography.caption)
                            }
                        }

                        Spacer(minLength: 12)

                        Text(isFlipped ? card.backText : card.frontText)
                            .novaTextStyle(NOVATypography.sectionTitle)
                            .multilineTextAlignment(.center)

                        if showHint && !isFlipped {
                            Text("Gợi ý: \(card.hintText)")
                                .novaTextStyle(NOVATypography.callout, color: NOVAColors.reviewAmber)
                        }

                        if isFlipped && !card.explanationText.isEmpty {
                            Divider()
                            Text(card.explanationText)
                                .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                                .multilineTextAlignment(.center)
                        }

                        Spacer(minLength: 12)
                    }
                    .frame(maxWidth: 640, minHeight: 280)
                }
                .onTapGesture {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        isFlipped.toggle()
                    }
                }
                .padding(.horizontal, NOVASpacing.lg)

                if isFlipped {
                    HStack(spacing: NOVASpacing.sm) {
                        ratingButton(card: card, rating: .again, title: "Quên", tint: NOVAColors.urgentCoral)
                        ratingButton(card: card, rating: .hard, title: "Khó", tint: NOVAColors.reviewAmber)
                        ratingButton(card: card, rating: .good, title: "Tốt", tint: NOVAColors.primaryAccent)
                        ratingButton(card: card, rating: .easy, title: "Dễ", tint: NOVAColors.masterySage)
                    }
                    .padding(.horizontal, NOVASpacing.lg)
                } else {
                    Button("Lật xem đáp án") {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            isFlipped = true
                        }
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .primary))
                }
            }
        }
        .padding(.vertical, NOVASpacing.lg)
        .navigationTitle("Ôn tập Flashcards")
        .novaCanvasSurface()
        .onAppear(perform: loadQueue)
    }

    private func ratingButton(card: Flashcard, rating: FlashcardRating, title: String, tint: Color) -> some View {
        let preview = SpacedRepetitionEngine.calculateNextSchedule(
            easeFactor: card.easeFactor,
            intervalDays: card.intervalDays,
            repetitions: card.repetitions,
            lapses: card.lapses,
            rating: rating
        )
        return Button {
            submitRating(rating, for: card)
        } label: {
            VStack(spacing: 2) {
                Text(title)
                    .font(NOVATypography.cardTitle)
                Text("\(preview.intervalDays)d")
                    .font(NOVATypography.micro)
                    .opacity(0.85)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous).fill(tint))
        }
        .buttonStyle(.plain)
    }

    private func loadQueue() {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        guard let deck = try? repo.fetchDeck(by: deckID) else { return }
        let due = repo.dueCards(in: deck)
        // Allow reviewing all cards in deck if user explicitly starts a practice session with 0 overdue cards
        queue = due.isEmpty ? (deck.flashcards ?? []).filter { !$0.isSoftDeleted } : due
        currentIndex = 0
        isFlipped = false
        showHint = false
        cardStartTime = Date()
    }

    private func submitRating(_ rating: FlashcardRating, for card: Flashcard) {
        let elapsed = Date().timeIntervalSince(cardStartTime)
        _ = try? SpacedRepetitionEngine.recordReview(
            for: card,
            rating: rating,
            responseTimeSeconds: elapsed,
            deviceID: deviceID,
            in: modelContext
        )
        reviewedCount += 1
        isFlipped = false
        showHint = false
        currentIndex += 1
        cardStartTime = Date()
    }
}
