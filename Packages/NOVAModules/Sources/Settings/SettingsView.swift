import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import Persistence
import AssetManagement
import CloudSync
import AIEngine

/// Modern Settings screen matching the NOVA Notes design reference (Profile, iCloud Sync, Appearance, Apple Pencil, Privacy & AI Keychain, Storage, Backup).
public struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    private let persistenceController: PersistenceController

    @State private var settings: AppSettings?
    @State private var displayName: String = "Người học NOVA"
    @State private var storageBytes: Int64 = 0
    @State private var backups: [BackupRecord] = []
    @State private var externalEndpoint: String = ""
    @State private var externalModelName: String = "gpt-4o-mini"
    @State private var externalAPIKeyDraft: String = ""
    @State private var hasStoredAPIKey: Bool = false
    @State private var statusBanner: String?

    public init(persistenceController: PersistenceController) {
        self.persistenceController = persistenceController
    }

    public var body: some View {
        Form {
            // Personal Local User Profile Card (Single-user, no login/registration)
            SwiftUI.Section {
                HStack(spacing: NOVASpacing.md) {
                    Circle()
                        .fill(NOVAColors.primaryGradient)
                        .frame(width: 56, height: 56)
                        .overlay(
                            Text(String(displayName.prefix(1)).uppercased())
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                        )
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Tên hiển thị cá nhân", text: $displayName)
                            .font(NOVATypography.cardTitle)
                            .onSubmit { saveDisplayName() }
                        Text("Chế độ cá nhân · Không tài khoản · Không quảng cáo")
                            .font(NOVATypography.caption)
                            .foregroundStyle(NOVAColors.inkSecondary)
                    }
                }
                .padding(.vertical, 4)
            }

            if let settings {
                // iCloud Sync Section
                SwiftUI.Section("Đồng bộ iCloud") {
                    Toggle("Tự động đồng bộ iCloud", isOn: Binding(
                        get: { settings.iCloudSyncEnabled },
                        set: { newValue in
                            settings.iCloudSyncEnabled = newValue
                            persistSettings(settings)
                        }
                    ))
                    .tint(NOVAColors.masterySage)

                    LabeledContent("Trạng thái") {
                        Text(persistenceController.syncStatusStore.snapshot.state.displayTitle)
                            .foregroundStyle(NOVAColors.primaryAccent)
                    }

                    Button("Đồng bộ & Kiểm tra toàn vẹn SHA-256") {
                        runManualSyncCheck()
                    }
                }

                // Study & Paper Appearance
                SwiftUI.Section("Giao diện & Mẫu giấy") {
                    Picker("Tông giấy mặc định", selection: Binding(
                        get: { NOVAPaperTone(rawValue: settings.defaultPaperToneRaw) ?? .ivory },
                        set: { newValue in
                            settings.defaultPaperToneRaw = newValue.rawValue
                            persistSettings(settings)
                        }
                    )) {
                        ForEach(NOVAPaperTone.allCases) { tone in
                            Text(tone.displayName).tag(tone)
                        }
                    }

                    Stepper("Phiên Pomodoro: \(settings.defaultStudyPomodoroMinutes) phút", value: Binding(
                        get: { settings.defaultStudyPomodoroMinutes },
                        set: { newValue in
                            settings.defaultStudyPomodoroMinutes = newValue
                            persistSettings(settings)
                        }
                    ), in: 10...90, step: 5)

                    Picker("Ngôn ngữ ưu tiên", selection: Binding(
                        get: { settings.preferredLanguageCode },
                        set: { newValue in
                            settings.preferredLanguageCode = newValue
                            persistSettings(settings)
                        }
                    )) {
                        Text("Tiếng Việt").tag("vi")
                        Text("English").tag("en")
                    }
                }

                // Privacy & AI Security
                SwiftUI.Section("Bảo mật & NOVA AI") {
                    Toggle("Ưu tiên AI trên thiết bị (Foundation Models)", isOn: Binding(
                        get: { settings.preferOnDeviceAI },
                        set: { newValue in
                            settings.preferOnDeviceAI = newValue
                            persistSettings(settings)
                        }
                    ))
                    .tint(NOVAColors.primaryAccent)

                    Toggle("Cho phép nhà cung cấp AI ngoài (Cần đồng ý)", isOn: Binding(
                        get: { settings.externalAIConsentGranted },
                        set: { newValue in
                            settings.externalAIConsentGranted = newValue
                            settings.externalAIConsentDate = newValue ? Date() : nil
                            persistSettings(settings)
                        }
                    ))
                    .tint(NOVAColors.aiAccent)

                    if settings.externalAIConsentGranted {
                        TextField("Endpoint URL (OpenAI-compatible)", text: $externalEndpoint)
                        TextField("Tên Model (vd: gpt-4o-mini)", text: $externalModelName)
                        SecureField(hasStoredAPIKey ? "Đã lưu API Key trong Keychain (nhập để thay)" : "Nhập API Key (lưu an toàn trong Keychain)", text: $externalAPIKeyDraft)
                        HStack {
                            Button("Lưu vào Keychain") {
                                saveExternalAICredentials()
                            }
                            Spacer()
                            if hasStoredAPIKey {
                                Button("Xoá Key", role: .destructive) {
                                    KeychainCredentialStore.delete(account: KeychainCredentialStore.apiKeyAccount)
                                    hasStoredAPIKey = false
                                    statusBanner = "Đã xoá API Key khỏi Keychain."
                                }
                            }
                        }
                    } else {
                        Text("Ghi chú, PDF và bản ghi âm cá nhân sẽ không bao giờ rời khỏi thiết bị khi tắt tuỳ chọn này.")
                            .font(NOVATypography.caption)
                            .foregroundStyle(NOVAColors.inkSecondary)
                    }
                }
            }

            // Storage & Backup
            SwiftUI.Section("Dung lượng & Sao lưu") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Dung lượng tài liệu cục bộ")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: storageBytes, countStyle: .file))
                            .foregroundStyle(NOVAColors.primaryAccent)
                            .fontWeight(.semibold)
                    }
                    ProgressView(value: min(1.0, Double(storageBytes) / Double(5_000_000_000)))
                        .tint(NOVAColors.primaryAccent)
                }

                Button("Tạo bản sao lưu JSON cục bộ ngay") {
                    createBackup()
                }

                ForEach(backups.prefix(3), id: \.id) { backup in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(backup.label).font(NOVATypography.caption)
                            Text("\(backup.recordCountSummary) · SHA-256 ✓")
                                .font(NOVATypography.micro)
                                .foregroundStyle(NOVAColors.inkSecondary)
                        }
                        Spacer()
                        Button("Khôi phục") {
                            restoreBackup(backup)
                        }
                        .font(NOVATypography.caption)
                    }
                }
            }

            if let statusBanner {
                SwiftUI.Section {
                    NOVABadge(statusBanner, systemImage: "checkmark.circle", tint: NOVAColors.masterySage)
                }
            }

            SwiftUI.Section("Giới thiệu NOVA Notes") {
                LabeledContent("Phiên bản", value: "2.0.0 (All Phases 1–8)")
                LabeledContent("Schema SwiftData", value: "V\(AppEnvironment.schemaVersion) · 32 Models")
                LabeledContent("Mã thiết bị", value: String(persistenceController.environment.deviceID.prefix(12)))
            }
        }
        .navigationTitle("Cài đặt")
        .onAppear(perform: loadData)
    }

    private func loadData() {
        let settingsRepo = AppSettingsRepository(context: modelContext, deviceID: persistenceController.environment.deviceID)
        settings = try? settingsRepo.fetchOrCreateSettings()

        let prefDesc = FetchDescriptor<UserPreference>(
            predicate: #Predicate<UserPreference> { $0.isSoftDeleted == false && $0.key == "profile.displayName" }
        )
        if let pref = try? modelContext.fetch(prefDesc).first, !pref.value.isEmpty {
            displayName = pref.value
        }

        storageBytes = AssetStorageService().totalStorageBytes()
        let backupService = BackupRestoreService(context: modelContext, deviceID: persistenceController.environment.deviceID)
        backups = (try? backupService.fetchBackupHistory()) ?? []

        externalEndpoint = KeychainCredentialStore.load(account: KeychainCredentialStore.endpointAccount) ?? ""
        externalModelName = KeychainCredentialStore.load(account: KeychainCredentialStore.modelAccount) ?? "gpt-4o-mini"
        hasStoredAPIKey = !(KeychainCredentialStore.load(account: KeychainCredentialStore.apiKeyAccount) ?? "").isEmpty
    }

    private func saveDisplayName() {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let prefDesc = FetchDescriptor<UserPreference>(
            predicate: #Predicate<UserPreference> { $0.isSoftDeleted == false && $0.key == "profile.displayName" }
        )
        if let existing = try? modelContext.fetch(prefDesc).first {
            existing.value = trimmed
            existing.touch(deviceID: persistenceController.environment.deviceID)
        } else {
            let pref = UserPreference(key: "profile.displayName", value: trimmed, category: "profile", deviceID: persistenceController.environment.deviceID)
            modelContext.insert(pref)
        }
        try? modelContext.save()
        statusBanner = "Đã lưu tên hiển thị '\(trimmed)'."
    }

    private func persistSettings(_ settings: AppSettings) {
        settings.touch(deviceID: persistenceController.environment.deviceID)
        try? modelContext.save()
    }

    private func saveExternalAICredentials() {
        do {
            try KeychainCredentialStore.save(externalEndpoint.trimmingCharacters(in: .whitespacesAndNewlines), account: KeychainCredentialStore.endpointAccount)
            try KeychainCredentialStore.save(externalModelName.trimmingCharacters(in: .whitespacesAndNewlines), account: KeychainCredentialStore.modelAccount)
            if !externalAPIKeyDraft.isEmpty {
                try KeychainCredentialStore.save(externalAPIKeyDraft, account: KeychainCredentialStore.apiKeyAccount)
                externalAPIKeyDraft = ""
                hasStoredAPIKey = true
            }
            statusBanner = "Đã lưu cấu hình AI an toàn trong Apple Keychain."
        } catch {
            statusBanner = "Lỗi Keychain: \(error.localizedDescription)"
        }
    }

    private func runManualSyncCheck() {
        let isCloudActive: Bool
        if case .cloudKitPrivate = persistenceController.activeMode {
            isCloudActive = true
        } else {
            isCloudActive = false
        }
        let service = AssetSyncService(
            context: modelContext,
            syncStatusStore: persistenceController.syncStatusStore,
            isCloudKitEnabled: isCloudActive,
            deviceID: persistenceController.environment.deviceID
        )
        Task {
            await service.processQueues()
            await MainActor.run {
                statusBanner = persistenceController.syncStatusStore.snapshot.statusDetail
            }
        }
    }

    private func createBackup() {
        let service = BackupRestoreService(context: modelContext, deviceID: persistenceController.environment.deviceID)
        if let record = try? service.createLocalBackup() {
            statusBanner = "Đã sao lưu (\(record.recordCountSummary))."
            loadData()
        }
    }

    private func restoreBackup(_ record: BackupRecord) {
        let service = BackupRestoreService(context: modelContext, deviceID: persistenceController.environment.deviceID)
        if let count = try? service.restoreBackup(record) {
            statusBanner = "Đã khôi phục \(count) bản ghi mới từ bản sao lưu."
        }
    }
}
