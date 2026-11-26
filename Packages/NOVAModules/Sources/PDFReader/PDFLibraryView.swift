import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import AppCore
import DesignSystem
import DataLayer
import PDFEngine

/// Library screen for importing, organizing, and opening study textbooks and lecture PDFs.
public struct PDFLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    private let router: NavigationRouter
    private let deviceID: String

    @State private var documents: [DataLayer.PDFDocument] = []
    @State private var subjects: [Subject] = []
    @State private var selectedSubjectID: UUID? = nil
    @State private var isImporterPresented = false
    @State private var errorMessage: String?

    public init(router: NavigationRouter, deviceID: String) {
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NOVASpacing.lg) {
                headerBanner
                subjectFilterBar

                if let errorMessage {
                    NOVABadge(errorMessage, systemImage: "exclamationmark.triangle", tint: NOVAColors.urgentCoral)
                }

                if documents.isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "doc.richtext",
                        title: "Chưa có tài liệu PDF",
                        message: "Nhập giáo trình, bài giảng PDF để đọc, đánh dấu highlight, ghi chú lề và nhờ NOVA AI tóm tắt theo từng chương.",
                        actionTitle: "Nhập tệp PDF"
                    ) {
                        isImporterPresented = true
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: NOVASpacing.md)], spacing: NOVASpacing.md) {
                        ForEach(documents, id: \.id) { pdf in
                            pdfCard(pdf)
                        }
                    }
                }
            }
            .padding(.vertical, NOVASpacing.lg)
            .novaAdaptiveContainer()
        }
        .navigationTitle("Tài liệu PDF")
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isImporterPresented = true
                } label: {
                    Label("Nhập PDF", systemImage: "doc.badge.plus")
                }
            }
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            handleImportResult(result)
        }
    }

    private var headerBanner: some View {
        NOVACard(background: NOVAColors.pastelSky) {
            HStack(spacing: NOVASpacing.md) {
                Image(systemName: "doc.richtext.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(NOVAColors.primaryAccent)
                    .frame(width: 56, height: 56)
                    .background(RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous).fill(.white.opacity(0.85)))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Đọc & Ghi chú Giáo trình PDF")
                        .novaTextStyle(NOVATypography.cardTitle)
                    Text("Tự động trích xuất văn bản tìm kiếm cục bộ, highlight và kết nối trực tiếp NOVA AI.")
                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                }
                Spacer()
                Button("Nhập PDF") {
                    isImporterPresented = true
                }
                .buttonStyle(NOVAButtonStyle(variant: .primary))
            }
        }
    }

    private var subjectFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NOVASpacing.xs) {
                Button {
                    selectedSubjectID = nil
                    reload()
                } label: {
                    NOVABadge("Tất cả", tint: selectedSubjectID == nil ? NOVAColors.primaryAccent : NOVAColors.inkSecondary)
                }
                .buttonStyle(.plain)

                ForEach(subjects, id: \.id) { subject in
                    Button {
                        selectedSubjectID = subject.id
                        reload()
                    } label: {
                        NOVABadge(
                            subject.name,
                            tint: selectedSubjectID == subject.id ? Color(hex: subject.colorHex) : NOVAColors.inkSecondary
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func pdfCard(_ pdf: DataLayer.PDFDocument) -> some View {
        let annCount = (pdf.annotations ?? []).filter { !$0.isSoftDeleted }.count
        return Button {
            router.navigate(to: .pdfReader(pdf.id))
        } label: {
            NOVACard(padding: NOVASpacing.sm) {
                VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                    ZStack(alignment: .topTrailing) {
                        RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                            .fill(NOVAColors.pastelLavender)
                            .frame(height: 108)
                            .overlay(
                                Image(systemName: "doc.text.fill")
                                    .font(.system(size: 34))
                                    .foregroundStyle(NOVAColors.primaryAccent)
                            )

                        if pdf.isTextIndexed {
                            NOVABadge("Đã lập chỉ mục", systemImage: "checkmark", tint: NOVAColors.masterySage)
                                .padding(8)
                        }
                    }

                    Text(pdf.title)
                        .novaTextStyle(NOVATypography.cardTitle)
                        .lineLimit(2)

                    HStack {
                        Text("\(pdf.pageCount) trang")
                        Text("·")
                        Text("\(annCount) chú thích")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: pdf.fileSizeBytes, countStyle: .file))
                    }
                    .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkSecondary)
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                let service = PDFStorageService(context: modelContext, deviceID: deviceID)
                try? service.softDelete(pdf)
                reload()
            } label: {
                Label("Chuyển vào thùng rác", systemImage: "trash")
            }
        }
    }

    private func reload() {
        let pdfService = PDFStorageService(context: modelContext, deviceID: deviceID)
        do {
            documents = try pdfService.fetchActivePDFs(forSubjectID: selectedSubjectID)
            let subjectDesc = FetchDescriptor<Subject>(
                predicate: #Predicate<Subject> { $0.isSoftDeleted == false },
                sortBy: [SortDescriptor(\Subject.sortOrder)]
            )
            subjects = try modelContext.fetch(subjectDesc)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let firstURL = urls.first else { return }
            let pdfService = PDFStorageService(context: modelContext, deviceID: deviceID)
            let targetSubject = subjects.first { $0.id == selectedSubjectID }
            do {
                let imported = try pdfService.importPDF(from: firstURL, subject: targetSubject)
                reload()
                router.navigate(to: .pdfReader(imported.id))
            } catch {
                errorMessage = "Không thể nhập PDF: \(error.localizedDescription)"
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }
}
