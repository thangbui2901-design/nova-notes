import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import PDFEngine
#if canImport(PDFKit)
import PDFKit
#endif
#if os(iOS)
import UIKit
#endif

/// Full PDF Reader with page thumbnail strip, persistent highlight/note annotations, and NOVA AI link.
public struct PDFReaderView: View {
    @Environment(\.modelContext) private var modelContext
    private let pdfID: UUID
    private let router: NavigationRouter
    private let deviceID: String

    @State private var document: DataLayer.PDFDocument?
    @State private var fileURL: URL?
    @State private var currentPageIndex: Int = 0
    @State private var annotations: [DataLayer.PDFAnnotation] = []
    @State private var selectedHighlightHex: String = "#F59E0B"
    @State private var isAnnotationSheetPresented = false
    @State private var isShowingAnnotationsDrawer = false
    @State private var draftQuotedText = ""
    @State private var draftNoteText = ""
    @State private var draftAnnotationKind: PDFAnnotationKind = .highlight

    public init(pdfID: UUID, router: NavigationRouter, deviceID: String) {
        self.pdfID = pdfID
        self.router = router
        self.deviceID = deviceID
    }

    public var body: some View {
        Group {
            if let document {
                VStack(spacing: 0) {
                    readerContent(document: document)
                    Divider()
                    annotationBottomBar(document: document)
                }
                .navigationTitle(document.title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
            } else {
                NOVAEmptyStateView(
                    systemImage: "doc.questionmark",
                    title: "Không tìm thấy PDF",
                    message: "Tệp PDF chưa được đồng bộ xuống thiết bị hoặc đã bị xoá."
                )
            }
        }
        .novaCanvasSurface()
        .onAppear(perform: reload)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if let document {
                    Button {
                        router.navigate(to: .aiContextAction(
                            entityType: "PDFDocument",
                            entityID: document.id,
                            promptHint: "Tóm tắt nội dung và các khái niệm cốt lõi của tài liệu '\(document.title)'"
                        ))
                    } label: {
                        Label("Tóm tắt AI", systemImage: "sparkles")
                    }

                    Button {
                        isShowingAnnotationsDrawer.toggle()
                    } label: {
                        Label("Chú thích (\(annotations.count))", systemImage: "highlighter")
                    }
                }
            }
        }
        .sheet(isPresented: $isAnnotationSheetPresented) {
            addAnnotationSheet
        }
        .sheet(isPresented: $isShowingAnnotationsDrawer) {
            annotationsListSheet
        }
    }

    @ViewBuilder
    private func readerContent(document: DataLayer.PDFDocument) -> some View {
        HStack(spacing: 0) {
            // Compact page rail inspired by the PDF screen in the reference design
            if document.pageCount > 0 {
                ScrollView {
                    LazyVStack(spacing: NOVASpacing.xs) {
                        ForEach(0..<document.pageCount, id: \.self) { idx in
                            Button {
                                currentPageIndex = idx
                                saveLastReadPage(idx)
                            } label: {
                                VStack(spacing: 2) {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(currentPageIndex == idx ? NOVAColors.pastelLavender : NOVAColors.elevatedSurface)
                                        .frame(width: 44, height: 56)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(
                                                    currentPageIndex == idx ? NOVAColors.primaryAccent : NOVAColors.hairlineBorder,
                                                    lineWidth: currentPageIndex == idx ? 2 : 1
                                                )
                                        )
                                        .overlay(
                                            Text("\(idx + 1)")
                                                .font(NOVATypography.micro)
                                                .foregroundStyle(NOVAColors.inkPrimary)
                                        )
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(NOVASpacing.xs)
                }
                .frame(width: 62)
                .background(NOVAColors.sidebarSurface)
                Divider()
            }

            // Main PDF renderer
            Group {
                #if os(iOS) && canImport(PDFKit)
                if let fileURL {
                    PDFKitViewRepresentable(url: fileURL, currentPageIndex: $currentPageIndex)
                } else {
                    NOVAEmptyStateView(
                        systemImage: "icloud.and.arrow.down",
                        title: "Tệp PDF chưa có bản cục bộ",
                        message: "Tài liệu đang chờ AssetSyncService tải xuống từ iCloud."
                    )
                }
                #else
                ScrollView {
                    VStack(alignment: .leading, spacing: NOVASpacing.md) {
                        NOVABadge("Trang \(currentPageIndex + 1) / \(max(1, document.pageCount))", tint: NOVAColors.primaryAccent)
                        Text(document.indexedTextSummary.isEmpty ? "Chưa có văn bản trích xuất." : document.indexedTextSummary)
                            .novaTextStyle(NOVATypography.editorialBody)
                    }
                    .padding(NOVASpacing.lg)
                }
                #endif
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func annotationBottomBar(document: DataLayer.PDFDocument) -> some View {
        HStack(spacing: NOVASpacing.sm) {
            Text("\(currentPageIndex + 1)/\(max(1, document.pageCount))")
                .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                .monospacedDigit()

            Divider().frame(height: 18)

            Button {
                draftAnnotationKind = .highlight
                isAnnotationSheetPresented = true
            } label: {
                Label("Highlight", systemImage: "highlighter")
                    .font(NOVATypography.caption)
            }
            .buttonStyle(.plain)

            Button {
                draftAnnotationKind = .stickyNote
                isAnnotationSheetPresented = true
            } label: {
                Label("Ghi chú", systemImage: "note.text.badge.plus")
                    .font(NOVATypography.caption)
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 6) {
                ForEach(["#F59E0B", "#EC4899", "#3B82F6", "#10B981", "#8B5CF6"], id: \.self) { hex in
                    Button {
                        selectedHighlightHex = hex
                    } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 20, height: 20)
                            .overlay(
                                Circle().strokeBorder(.white, lineWidth: selectedHighlightHex == hex ? 2 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, NOVASpacing.md)
        .padding(.vertical, NOVASpacing.xs + 2)
        .background(NOVAColors.elevatedSurface)
    }

    private var addAnnotationSheet: some View {
        NavigationStack {
            Form {
                SwiftUI.Section("Chú thích tại trang \(currentPageIndex + 1)") {
                    Picker("Loại chú thích", selection: $draftAnnotationKind) {
                        Text("Highlight").tag(PDFAnnotationKind.highlight)
                        Text("Ghi chú dính").tag(PDFAnnotationKind.stickyNote)
                        Text("Đánh dấu trang").tag(PDFAnnotationKind.bookmark)
                        Text("Gạch chân").tag(PDFAnnotationKind.underline)
                    }
                    TextField("Đoạn trích từ PDF (tuỳ chọn)", text: $draftQuotedText, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Ghi chú cá nhân của bạn", text: $draftNoteText, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Thêm chú thích")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { isAnnotationSheetPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        saveAnnotation()
                        isAnnotationSheetPresented = false
                    }
                    .disabled(draftQuotedText.isEmpty && draftNoteText.isEmpty)
                }
            }
        }
    }

    private var annotationsListSheet: some View {
        NavigationStack {
            List {
                if annotations.isEmpty {
                    Text("Chưa có chú thích nào trong tài liệu này.")
                        .foregroundStyle(NOVAColors.inkSecondary)
                } else {
                    ForEach(annotations, id: \.id) { ann in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                NOVABadge("Trang \(ann.pageIndex + 1)", tint: Color(hex: ann.colorHex))
                                Text(ann.kind.rawValue.capitalized)
                                    .novaTextStyle(NOVATypography.micro, color: NOVAColors.inkSecondary)
                                Spacer()
                            }
                            if !ann.quotedText.isEmpty {
                                Text("“\(ann.quotedText)”")
                                    .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkPrimary)
                                    .padding(6)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: ann.colorHex).opacity(0.16)))
                            }
                            if !ann.noteText.isEmpty {
                                Text(ann.noteText)
                                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            currentPageIndex = ann.pageIndex
                            isShowingAnnotationsDrawer = false
                        }
                    }
                }
            }
            .navigationTitle("Chú thích PDF")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Đóng") { isShowingAnnotationsDrawer = false }
                }
            }
        }
    }

    private func reload() {
        let service = PDFStorageService(context: modelContext, deviceID: deviceID)
        guard let doc = try? service.fetchPDF(by: pdfID) else { return }
        self.document = doc
        self.fileURL = service.resolveLocalURL(for: doc)
        self.currentPageIndex = doc.lastReadPageIndex
        self.annotations = service.activeAnnotations(for: doc)
    }

    private func saveLastReadPage(_ idx: Int) {
        guard let document else { return }
        let service = PDFStorageService(context: modelContext, deviceID: deviceID)
        try? service.updateLastReadPage(idx, for: document)
    }

    private func saveAnnotation() {
        guard let document else { return }
        let service = PDFStorageService(context: modelContext, deviceID: deviceID)
        _ = try? service.addAnnotation(
            to: document,
            pageIndex: currentPageIndex,
            kind: draftAnnotationKind,
            colorHex: selectedHighlightHex,
            quotedText: draftQuotedText.trimmingCharacters(in: .whitespacesAndNewlines),
            noteText: draftNoteText.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        draftQuotedText = ""
        draftNoteText = ""
        reload()
    }
}

#if os(iOS) && canImport(PDFKit)
private struct PDFKitViewRepresentable: UIViewRepresentable {
    let url: URL
    @Binding var currentPageIndex: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = UIColor(NOVAColors.canvasBackground)
        if let pdfDoc = PDFKit.PDFDocument(url: url) {
            pdfView.document = pdfDoc
            if currentPageIndex < pdfDoc.pageCount, let page = pdfDoc.page(at: currentPageIndex) {
                pdfView.go(to: page)
            }
        }
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.pageChanged(_:)),
            name: .PDFViewPageChanged,
            object: pdfView
        )
        return pdfView
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        context.coordinator.parent = self
        guard let doc = uiView.document,
              currentPageIndex >= 0,
              currentPageIndex < doc.pageCount,
              let targetPage = doc.page(at: currentPageIndex) else { return }
        if uiView.currentPage != targetPage {
            uiView.go(to: targetPage)
        }
    }

    final class Coordinator: NSObject {
        var parent: PDFKitViewRepresentable
        init(parent: PDFKitViewRepresentable) {
            self.parent = parent
        }

        @MainActor
        @objc func pageChanged(_ notification: Notification) {
            guard let pdfView = notification.object as? PDFView,
                  let doc = pdfView.document,
                  let page = pdfView.currentPage else { return }
            let idx = doc.index(for: page)
            if idx != NSNotFound && idx != parent.currentPageIndex {
                parent.currentPageIndex = idx
            }
        }
    }
}
#endif
