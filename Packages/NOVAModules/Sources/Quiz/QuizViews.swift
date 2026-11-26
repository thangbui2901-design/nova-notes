import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import StudyEngine

/// Quiz library, custom quiz builder, and interactive 4-format Quiz Player with explanations.
public struct QuizListView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let deviceID: String

    @State private var quizzes: [Quiz] = []
    @State private var isCreatingQuiz = false
    @State private var newQuizTitle = ""
    @State private var newQuizTopic = ""
    @State private var timeLimitMinutes = 10

    public init(router: NavigationRouter, deviceID: String) {
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                if quizzes.isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "checklist",
                        title: "Chưa có bài kiểm tra",
                        message: "Tạo bài kiểm tra trắc nghiệm, Đúng/Sai, Điền khuyết, Tự luận ngắn hoặc nhờ NOVA AI tạo tự động từ ghi chú.",
                        actionTitle: "Tạo bài kiểm tra"
                    ) {
                        isCreatingQuiz = true
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                        ForEach(quizzes, id: \.id) { quiz in
                            quizCard(quiz)
                        }
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
        .navigationTitle("Kiểm tra · Quiz")
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreatingQuiz = true
                } label: {
                    Label("Tạo Quiz", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isCreatingQuiz) {
            NavigationStack {
                Form {
                    SwiftUI.Section("Thông tin Quiz") {
                        TextField("Tiêu đề bài kiểm tra", text: $newQuizTitle)
                        TextField("Chủ đề / chương (tuỳ chọn)", text: $newQuizTopic)
                        Stepper("Thời gian: \(timeLimitMinutes) phút", value: $timeLimitMinutes, in: 0...120, step: 5)
                    }
                }
                .navigationTitle("Tạo bài kiểm tra")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Huỷ") { isCreatingQuiz = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Tạo") {
                            let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                            if let created = try? repo.createQuiz(
                                title: newQuizTitle,
                                topicDescription: newQuizTopic,
                                timeLimitMinutes: timeLimitMinutes
                            ) {
                                newQuizTitle = ""
                                newQuizTopic = ""
                                isCreatingQuiz = false
                                reload()
                                router.navigate(to: .quizDetail(created.id))
                            }
                        }
                        .disabled(newQuizTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    private func quizCard(_ quiz: Quiz) -> some View {
        let qCount = (quiz.questions ?? []).filter { !$0.isSoftDeleted }.count
        let bestScore = (quiz.attempts ?? []).filter { !$0.isSoftDeleted }.map(\.accuracyPercentage).max()

        return Button {
            router.navigate(to: .quizDetail(quiz.id))
        } label: {
            NOVACard(background: NOVAColors.pastelHoney) {
                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                    HStack {
                        Image(systemName: "checkmark.circle.badge.questionmark")
                            .foregroundStyle(NOVAColors.reviewAmber)
                        if quiz.isAIGenerated {
                            AIGeneratedBadge()
                        }
                        Spacer()
                        if let bestScore {
                            NOVABadge("Cao nhất \(Int(bestScore.rounded()))%", tint: NOVAColors.masterySage)
                        }
                    }

                    Text(quiz.title)
                        .novaTextStyle(NOVATypography.cardTitle)
                        .lineLimit(2)

                    Text("\(qCount) câu hỏi · \(quiz.timeLimitMinutes > 0 ? "\(quiz.timeLimitMinutes) phút" : "Không giới hạn")")
                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }

    private func reload() {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        quizzes = (try? repo.fetchQuizzes()) ?? []
    }
}

public struct QuizDetailAndPlayerView: View {
    @Environment(\.modelContext) private var modelContext
    private let quizID: UUID
    private let deviceID: String

    @State private var quiz: Quiz?
    @State private var questions: [QuizQuestion] = []
    @State private var isPlaying = false
    @State private var submittedAnswers: [UUID: String] = [:]
    @State private var gradingReport: QuizGradingReport?

    // Add question sheet
    @State private var isAddingQuestion = false
    @State private var qType: QuizQuestionType = .multipleChoice
    @State private var qPrompt = ""
    @State private var qChoicesText = "Lựa chọn A\nLựa chọn B\nLựa chọn C\nLựa chọn D"
    @State private var qCorrectAnswer = ""
    @State private var qExplanation = ""

    public init(quizID: UUID, deviceID: String) {
        self.quizID = quizID
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let quiz {
                ScrollView {
                    VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                        if let report = gradingReport {
                            reportView(report: report)
                        } else if isPlaying {
                            activeQuizPlayer(quiz: quiz)
                        } else {
                            overviewSection(quiz: quiz)
                        }
                    }
                    .padding(.vertical, NOVASpacing.lg)
                    .novaAdaptiveContainer()
                }
                .navigationTitle(quiz.title)
            } else {
                NOVAEmptyStateView(systemImage: "questionmark.circle", title: "Không tìm thấy bài kiểm tra", message: "Quiz đã bị xoá.")
            }
        }
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isAddingQuestion = true
                } label: {
                    Label("Thêm câu hỏi", systemImage: "plus")
                }
                .disabled(quiz == nil || isPlaying)
            }
        }
        .sheet(isPresented: $isAddingQuestion) {
            addQuestionSheet
        }
    }

    private func overviewSection(quiz: Quiz) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.md) {
            NOVACard(background: NOVAColors.pastelLavender) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(quiz.title).novaTextStyle(NOVATypography.sectionTitle)
                        Text("\(questions.count) câu hỏi sẵn sàng")
                            .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                    }
                    Spacer()
                    Button("Bắt đầu làm bài") {
                        submittedAnswers = [:]
                        gradingReport = nil
                        isPlaying = true
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .primary))
                    .disabled(questions.isEmpty)
                }
            }

            ForEach(Array(questions.enumerated()), id: \.element.id) { idx, q in
                NOVACard(padding: NOVASpacing.sm) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            NOVABadge("Câu \(idx + 1) · \(q.questionType.rawValue)", tint: NOVAColors.primaryAccent)
                            Spacer()
                        }
                        Text(q.prompt).novaTextStyle(NOVATypography.cardTitle)
                    }
                }
            }
        }
    }

    private func activeQuizPlayer(quiz: Quiz) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.md) {
            ForEach(Array(questions.enumerated()), id: \.element.id) { idx, question in
                NOVACard {
                    VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                        Text("Câu \(idx + 1): \(question.prompt)")
                            .novaTextStyle(NOVATypography.cardTitle)

                        switch question.questionType {
                        case .multipleChoice:
                            ForEach(question.choices, id: \.self) { choice in
                                Button {
                                    submittedAnswers[question.id] = choice
                                } label: {
                                    HStack {
                                        Image(systemName: submittedAnswers[question.id] == choice ? "largecircle.fill.circle" : "circle")
                                            .foregroundStyle(NOVAColors.primaryAccent)
                                        Text(choice).novaTextStyle(NOVATypography.body)
                                        Spacer()
                                    }
                                    .padding(NOVASpacing.xs)
                                    .background(
                                        RoundedRectangle(cornerRadius: NOVARadius.sm)
                                            .fill(submittedAnswers[question.id] == choice ? NOVAColors.pastelLavender : Color.clear)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        case .trueFalse:
                            HStack(spacing: NOVASpacing.sm) {
                                ForEach(["Đúng", "Sai"], id: \.self) { option in
                                    Button(option) {
                                        submittedAnswers[question.id] = option
                                    }
                                    .buttonStyle(NOVAButtonStyle(variant: submittedAnswers[question.id] == option ? .primary : .secondary))
                                }
                            }
                        case .fillInTheBlank, .shortAnswer:
                            TextField(
                                "Nhập câu trả lời của bạn…",
                                text: Binding(
                                    get: { submittedAnswers[question.id] ?? "" },
                                    set: { submittedAnswers[question.id] = $0 }
                                )
                            )
                            .textFieldStyle(.roundedBorder)
                        }
                    }
                }
            }

            Button("Nộp bài & Chấm điểm") {
                if let outcome = try? QuizScoringEngine.submitAttempt(
                    for: quiz,
                    submittedAnswers: submittedAnswers,
                    deviceID: deviceID,
                    in: modelContext
                ) {
                    gradingReport = outcome.report
                    isPlaying = false
                }
            }
            .buttonStyle(NOVAButtonStyle(variant: .primary, isFullWidth: true))
        }
    }

    private func reportView(report: QuizGradingReport) -> some View {
        VStack(alignment: .leading, spacing: NOVASpacing.md) {
            NOVACard(background: NOVAColors.pastelMint) {
                VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                    Text("Kết quả: \(Int(report.accuracyPercentage.rounded()))%")
                        .novaTextStyle(NOVATypography.displayTitle, color: NOVAColors.masterySage)
                    Text(report.analysisSummary)
                        .novaTextStyle(NOVATypography.callout)
                    Button("Làm lại") {
                        submittedAnswers = [:]
                        gradingReport = nil
                        isPlaying = true
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .secondary))
                }
            }

            ForEach(report.itemResults) { item in
                NOVACard(padding: NOVASpacing.sm) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: item.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(item.isCorrect ? NOVAColors.masterySage : NOVAColors.urgentCoral)
                            Text(item.prompt).novaTextStyle(NOVATypography.cardTitle)
                        }
                        Text("Bạn trả lời: \(item.submittedAnswer.isEmpty ? "(Bỏ trống)" : item.submittedAnswer)")
                            .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                        if !item.isCorrect {
                            Text("Đáp án đúng: \(item.correctAnswer)")
                                .novaTextStyle(NOVATypography.caption, color: NOVAColors.masterySage)
                        }
                        if !item.explanation.isEmpty {
                            Text("Giải thích: \(item.explanation)")
                                .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkPrimary)
                        }
                    }
                }
            }
        }
    }

    private var addQuestionSheet: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Loại câu hỏi") {
                    Picker("Định dạng", selection: $qType) {
                        Text("Trắc nghiệm (MCQ)").tag(QuizQuestionType.multipleChoice)
                        Text("Đúng / Sai").tag(QuizQuestionType.trueFalse)
                        Text("Điền khuyết").tag(QuizQuestionType.fillInTheBlank)
                        Text("Trả lời ngắn").tag(QuizQuestionType.shortAnswer)
                    }
                }
                SwiftUI.Section("Nội dung") {
                    TextField("Câu hỏi", text: $qPrompt, axis: .vertical)
                    if qType == .multipleChoice {
                        TextField("Mỗi đáp án 1 dòng", text: $qChoicesText, axis: .vertical)
                            .lineLimit(4...6)
                    }
                    TextField("Đáp án đúng (vd: Đúng / Lựa chọn A)", text: $qCorrectAnswer)
                    TextField("Giải thích đáp án", text: $qExplanation, axis: .vertical)
                }
            }
            .navigationTitle("Thêm câu hỏi")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { isAddingQuestion = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        if let quiz {
                            let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                            let choices = qType == .multipleChoice
                                ? qChoicesText.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                                : (qType == .trueFalse ? ["Đúng", "Sai"] : [])
                            _ = try? repo.addQuestion(
                                to: quiz,
                                type: qType,
                                prompt: qPrompt,
                                choices: choices,
                                correctAnswer: qCorrectAnswer,
                                explanation: qExplanation
                            )
                            qPrompt = ""
                            qCorrectAnswer = ""
                            qExplanation = ""
                            isAddingQuestion = false
                            reload()
                        }
                    }
                    .disabled(qPrompt.isEmpty || qCorrectAnswer.isEmpty)
                }
            }
        }
    }

    private func reload() {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        quiz = try? repo.fetchQuiz(by: quizID)
        questions = (quiz?.questions ?? []).filter { !$0.isSoftDeleted }.sorted { $0.orderIndex < $1.orderIndex }
    }
}
