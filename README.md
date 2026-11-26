# NOVA Notes V2 — Personal AI Learning Ecosystem

Ứng dụng học tập cá nhân native cho **iPhone, iPad & Apple Pencil**, xây dựng bằng **Swift 6**, **SwiftUI**, **SwiftData**, **CloudKit**, **PencilKit**, **PDFKit**, **Vision**, **AVFoundation**, **Speech**, và **Foundation Models**.

## Tiến độ triển khai (8 Phases)

- **Phase 1: Foundation and Design System** — *Hoàn thành*
  - `AppCore`, `DesignSystem`, `DataLayer` (32 SwiftData model tương thích CloudKit + `NOVASchemaV1` + `NOVAMigrationPlan`), `Persistence` (`ModelContainerFactory`, `PersistenceController`, `DefaultDataSeeder`, `SoftDeleteService`, `RelationshipReconciler`, repositories), unit tests.
- **Phase 2: Core Learning Workspace** — *Hoàn thành*
  - Core modules: `NoteEngine` (`NotebookRepository`, `NoteFormattingService`), `SearchEngine` (`LocalSearchService` hỗ trợ tìm kiếm tiếng Việt không dấu/có dấu).
  - Feature modules: `Dashboard`, `Subjects`, `Notebooks`, `Notes` (trình soạn thảo ghi chú có mẫu giấy vector, Markdown preview, auto-save, quản lý Tag & Global Search).
  - Cấu hình `NOVANotesSideload` + GitHub Actions xuất file `.ipa` cài trực tiếp lên iPhone/iPad từ máy Windows.
- **Phase 3: PDF and Drawing** — *Tiếp theo*
- **Phase 4: Complete Study System** — *Chưa triển khai*
- **Phase 5: AI Learning Engine** — *Chưa triển khai*
- **Phase 6: iCloud Synchronization** — *Chưa triển khai*
- **Phase 7: Knowledge Library and Analytics** — *Chưa triển khai*
- **Phase 8: Optimization and Testing** — *Chưa triển khai*

---

## Cách cài thử lên iPhone / iPad từ máy Windows (Không cần Mac)

1. Tạo một repository trên **GitHub** và đẩy toàn bộ thư mục dự án lên nhánh `main`:
   ```powershell
   git init
   git add .
   git commit -m "NOVA Notes Phase 1 & 2"
   git branch -M main
   git remote add origin https://github.com/<tai-khoan-cua-ban>/<ten-repo>.git
   git push -u origin main
   ```
2. Mở tab **Actions** trên GitHub → chọn workflow **iOS Build, Test & Sideload IPA**.
3. Sau khi job `Build Sideloadable Unsigned IPA` chạy xong, tải artifact **`NOVANotes-Sideload-IPA`** về máy Windows và giải nén lấy file `NOVANotes-Sideload.ipa`.
4. Cài **Sideloadly** (hoặc **AltStore**) trên Windows, cắm cáp USB vào iPhone/iPad, kéo thả file `NOVANotes-Sideload.ipa` vào và ký bằng Apple ID thường của bạn.
5. Trên iPhone/iPad: vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** để tin cậy chứng chỉ Apple ID và mở **NOVA Notes**!

> Bản `NOVANotesSideload` chạy hoàn toàn **Local-first SQLite** (tắt CloudKit entitlement để tương thích Apple ID miễn phí không cần gói Developer $99/năm).

---

## Kiểm tra tĩnh trên Windows

```powershell
powershell -ExecutionPolicy Bypass -File scripts/verify_project.ps1
```

## Build & Test trên macOS (Xcode 16+ / Swift 6)

```bash
cd Packages/NOVAModules && swift test
cd ../.. && xcodegen generate && open NOVANotes.xcodeproj
```
