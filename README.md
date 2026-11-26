# NOVA Notes V2 — Personal AI Learning Ecosystem (Complete Phases 1–8)

Ứng dụng học tập cá nhân native cho **iPhone, iPad & Apple Pencil**, xây dựng bằng **Swift 6**, **SwiftUI**, **SwiftData**, **CloudKit**, **PencilKit**, **PDFKit**, **Vision**, **AVFoundation**, **Speech**, và **Foundation Models**.

## Kiến trúc hoàn thiện (14 Core Modules + 12 Feature Modules + 32 SwiftData Models)

- **Phase 1: Foundation & Design System** — `AppCore`, `DesignSystem` (Lavender Pastel & AppIcon tùy chỉnh), `DataLayer` (32 model chuẩn CloudKit + `NOVASchemaV1` + `NOVAMigrationPlan`), `Persistence`.
- **Phase 2: Core Learning Workspace** — `NoteEngine`, `SearchEngine`, `Dashboard`, `Subjects`, `Notebooks`, `Notes` (mẫu giấy vector, Markdown preview, auto-save, Tags, Global Search tiếng Việt không dấu).
- **Phase 3: PDF & Drawing** — `AssetManagement` (SHA-256), `DrawingEngine` (`PencilKit` + `Vision` OCR tiếng Việt/Anh), `PDFEngine`, `Drawing`, `PDFReader` (nhập PDF, thanh thumbnail, highlight, ghi chú lề).
- **Phase 4: Complete Study System** — `StudyEngine` (thuật toán SM-2 + chấm điểm Quiz 4 định dạng), `Flashcards`, `Quiz`, `StudyPlanner` (Pomodoro Timer, Nhiệm vụ, Mục tiêu).
- **Phase 5: AI Learning Engine** — `AIEngine` (`FoundationModels` on-device + `ExternalConfiguredAIProvider` qua Keychain có consent gate + `LocalOfflineStudyProvider` trích dẫn nguồn thật), `AIAssistant` (Gia sư AI, Tóm tắt, Sinh Flashcard cho sửa trước khi lưu, Sinh Quiz, Sơ đồ tư duy chỉnh sửa được, Lập lịch học, Hỏi đáp tri thức RAG, Trợ lý viết).
- **Phase 6: Automatic iCloud Sync & Audio** — `CloudSync` (`AssetSyncService` CKAsset upload/download queue, NWPathMonitor, Retry backoff, Conflict Detection, `BackupRestoreService` JSON + SHA-256), `AudioEngine` (`AVFoundation` + `Speech`).
- **Phase 7: Knowledge Library & Analytics** — `AnalyticsEngine`, `KnowledgeLibrary` (Thống kê chuỗi ngày học, Tóm tắt AI, Thùng rác khôi phục), `Settings`.
- **Phase 8: Optimization & Testing** — 9 bộ Unit Test tự động (`AppCoreTests`, `DataLayerTests`, `PersistenceTests`, `NoteEngineTests`, `SearchEngineTests`, `AssetManagementTests`, `StudyEngineTests`, `AIEngineTests`, `CloudSyncTests`) + CI build `.ipa` tự động.

## Cài đặt bản `.ipa` lên iPhone/iPad từ Windows

1. Đẩy code lên GitHub (`git push`) → mở tab **Actions** → tải artifact **`NOVANotes-Sideload-IPA`**.
2. Giải nén `NOVANotes-Sideload.ipa` và cài bằng **Sideloadly** hoặc **AltStore** trên Windows.
