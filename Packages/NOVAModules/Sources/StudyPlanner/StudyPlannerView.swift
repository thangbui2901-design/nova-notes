import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import StudyEngine

/// Study Planner combining live Pomodoro Study Timer, Study Tasks, and Study Goals.
public struct StudyPlannerView: View {
    @Environment(\.modelContext) private var modelContext
    private let deviceID: String

    @State private var tasks: [StudyTask] = []
    @State private var goals: [StudyGoal] = []

    // Live Pomodoro Timer state
    @State private var totalSeconds: Int = 25 * 60
    @State private var remainingSeconds: Int = 25 * 60
    @State private var isTimerRunning: Bool = false
    @State private var timerStatusMessage: String?

    // Creation sheets
    @State private var isAddingTask = false
    @State private var newTaskTitle = ""
    @State private var newTaskMinutes = 30
    @State private var newTaskPriority: StudyTaskPriority = .medium
    @State private var newTaskDueDate = Date().addingTimeInterval(86_400)

    @State private var isAddingGoal = false
    @State private var newGoalTitle = ""
    @State private var newGoalTarget: Double = 60

    public init(deviceID: String) {
        self.deviceID = deviceID
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                pomodoroTimerCard
                goalsSection
                tasksSection
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
        .navigationTitle("Kế hoạch & Đồng hồ học")
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .task(id: isTimerRunning) {
            guard isTimerRunning else { return }
            while isTimerRunning && remainingSeconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, isTimerRunning else { break }
                remainingSeconds -= 1
                if remainingSeconds == 0 {
                    completeFocusSession()
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    isAddingTask = true
                } label: {
                    Label("Thêm việc", systemImage: "checklist")
                }
                Button {
                    isAddingGoal = true
                } label: {
                    Label("Thêm mục tiêu", systemImage: "target")
                }
            }
        }
        .sheet(isPresented: $isAddingTask) { addTaskSheet }
        .sheet(isPresented: $isAddingGoal) { addGoalSheet }
    }

    private var pomodoroTimerCard: some View {
        let progress = totalSeconds > 0 ? Double(totalSeconds - remainingSeconds) / Double(totalSeconds) : 0
        return NOVACard(background: NOVAColors.pastelLavender) {
            VStack(spacing: NOVASpacing.md) {
                HStack {
                    NOVABadge("Đồng hồ Pomodoro", systemImage: "timer", tint: NOVAColors.primaryAccent)
                    Spacer()
                    HStack(spacing: 6) {
                        presetButton(minutes: 25, label: "25p")
                        presetButton(minutes: 45, label: "45p")
                        presetButton(minutes: 5, label: "Nghỉ 5p")
                    }
                }

                Text(formattedTime(remainingSeconds))
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(NOVAColors.inkPrimary)

                ProgressView(value: progress)
                    .tint(NOVAColors.primaryAccent)

                HStack(spacing: NOVASpacing.sm) {
                    Button(isTimerRunning ? "Tạm dừng" : "Bắt đầu tập trung") {
                        isTimerRunning.toggle()
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .primary))

                    Button("Đặt lại") {
                        isTimerRunning = false
                        remainingSeconds = totalSeconds
                    }
                    .buttonStyle(NOVAButtonStyle(variant: .secondary))

                    if remainingSeconds < totalSeconds {
                        Button("Lưu phiên") {
                            completeFocusSession()
                        }
                        .buttonStyle(NOVAButtonStyle(variant: .secondary))
                    }
                }

                if let timerStatusMessage {
                    NOVABadge(timerStatusMessage, systemImage: "checkmark.circle", tint: NOVAColors.masterySage)
                }
            }
        }
    }

    private func presetButton(minutes: Int, label: String) -> some View {
        Button(label) {
            isTimerRunning = false
            totalSeconds = minutes * 60
            remainingSeconds = totalSeconds
        }
        .font(NOVATypography.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(NOVAColors.elevatedSurface))
        .buttonStyle(.plain)
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            HStack {
                Text("Mục tiêu học tập").novaTextStyle(NOVATypography.sectionTitle)
                Spacer()
                Button("+ Mục tiêu") { isAddingGoal = true }
                    .font(NOVATypography.caption)
                    .foregroundStyle(NOVAColors.primaryAccent)
            }

            if goals.isEmpty {
                NOVACard {
                    Text("Chưa có mục tiêu nào. Tạo mục tiêu số phút học mỗi ngày hoặc chuẩn bị thi để theo dõi tiến độ.")
                        .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                    ForEach(goals, id: \.id) { goal in
                        NOVACard(padding: NOVASpacing.sm, background: NOVAColors.pastelSky) {
                            VStack(alignment: .leading, spacing: NOVASpacing.xs) {
                                HStack {
                                    Text(goal.title).novaTextStyle(NOVATypography.cardTitle)
                                    Spacer()
                                    Text("\(Int(goal.currentValue))/\(Int(goal.targetValue))")
                                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.primaryAccent)
                                }
                                ProgressView(value: goal.currentValue, total: max(1, goal.targetValue))
                                    .tint(NOVAColors.primaryAccent)
                                Button("+10 tiến độ") {
                                    let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                                    try? repo.advanceGoal(goal, by: 10)
                                    reload()
                                }
                                .font(NOVATypography.caption)
                                .foregroundStyle(NOVAColors.primaryAccent)
                            }
                        }
                    }
                }
            }
        }
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: NOVASpacing.sm) {
            HStack {
                Text("Kế hoạch & Nhiệm vụ").novaTextStyle(NOVATypography.sectionTitle)
                Spacer()
                Button("+ Nhiệm vụ") { isAddingTask = true }
                    .font(NOVATypography.caption)
                    .foregroundStyle(NOVAColors.primaryAccent)
            }

            if tasks.isEmpty {
                NOVAEmptyStateView(
                    systemImage: "calendar.badge.plus",
                    title: "Chưa có nhiệm vụ ôn tập",
                    message: "Lên danh sách bài cần ôn hoặc để NOVA AI lập lịch ôn tập tự động theo hạn thi.",
                    actionTitle: "Thêm nhiệm vụ"
                ) {
                    isAddingTask = true
                }
            } else {
                VStack(spacing: NOVASpacing.xs) {
                    ForEach(tasks, id: \.id) { task in
                        NOVACard(padding: NOVASpacing.sm) {
                            HStack(spacing: NOVASpacing.sm) {
                                Button {
                                    let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                                    try? repo.toggleTaskCompletion(task)
                                    reload()
                                } label: {
                                    Image(systemName: task.status == .completed ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(task.status == .completed ? NOVAColors.masterySage : NOVAColors.primaryAccent)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.title)
                                        .novaTextStyle(NOVATypography.cardTitle)
                                        .strikethrough(task.status == .completed)
                                    HStack(spacing: 6) {
                                        Text("\(task.estimatedMinutes) phút")
                                        if let due = task.dueDate {
                                            Text("· Hạn:")
                                            Text(due, style: .date)
                                        }
                                    }
                                    .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkSecondary)
                                }
                                Spacer()
                                if task.isAIGenerated {
                                    AIGeneratedBadge()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var addTaskSheet: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Nhiệm vụ mới") {
                    TextField("Tên nhiệm vụ (vd: Ôn lại kiến thức Toán)", text: $newTaskTitle)
                    Stepper("Ước lượng: \(newTaskMinutes) phút", value: $newTaskMinutes, in: 5...240, step: 5)
                    DatePicker("Hạn hoàn thành", selection: $newTaskDueDate, displayedComponents: .date)
                    Picker("Độ ưu tiên", selection: $newTaskPriority) {
                        Text("Thấp").tag(StudyTaskPriority.low)
                        Text("Trung bình").tag(StudyTaskPriority.medium)
                        Text("Cao").tag(StudyTaskPriority.high)
                        Text("Khẩn cấp").tag(StudyTaskPriority.urgent)
                    }
                }
            }
            .navigationTitle("Thêm nhiệm vụ")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Huỷ") { isAddingTask = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                        _ = try? repo.createTask(
                            title: newTaskTitle,
                            dueDate: newTaskDueDate,
                            estimatedMinutes: newTaskMinutes,
                            priority: newTaskPriority
                        )
                        newTaskTitle = ""
                        isAddingTask = false
                        reload()
                    }
                    .disabled(newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var addGoalSheet: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Mục tiêu học tập") {
                    TextField("Mục tiêu (vd: Học 60 phút mỗi ngày)", text: $newGoalTitle)
                    Stepper("Chỉ tiêu: \(Int(newGoalTarget))", value: $newGoalTarget, in: 10...1000, step: 10)
                }
            }
            .navigationTitle("Thêm mục tiêu")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Huỷ") { isAddingGoal = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
                        _ = try? repo.createGoal(title: newGoalTitle, targetValue: newGoalTarget)
                        newGoalTitle = ""
                        isAddingGoal = false
                        reload()
                    }
                    .disabled(newGoalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func completeFocusSession() {
        isTimerRunning = false
        let elapsed = max(60, totalSeconds - remainingSeconds)
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        _ = try? repo.logStudySession(kind: .pomodoroFocus, durationSeconds: elapsed)
        remainingSeconds = totalSeconds
        timerStatusMessage = "Đã lưu phiên học \(elapsed / 60) phút vào thống kê!"
    }

    private func formattedTime(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func reload() {
        let repo = StudyRepository(context: modelContext, deviceID: deviceID)
        tasks = (try? repo.fetchTasks()) ?? []
        goals = (try? repo.fetchGoals()) ?? []
    }
}
