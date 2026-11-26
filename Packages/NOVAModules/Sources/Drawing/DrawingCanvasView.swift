import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import DataLayer
import AssetManagement
import DrawingEngine
#if os(iOS) && canImport(PencilKit)
import PencilKit
import UIKit
#endif

/// Interactive Apple Pencil / touch drawing canvas backed by PencilKit, PaperCanvasBackground, and Vision OCR.
public struct DrawingCanvasView: View {
    @Environment(\.modelContext) private var modelContext
    private let pageID: UUID
    private let deviceID: String

    @State private var notePage: NotePage?
    @State private var drawingDoc: DrawingDocument?
    @State private var selectedInkHex: String = NOVAColors.inkPaletteHexes.first ?? "#1E1B3A"
    @State private var selectedToolKind: DrawingToolKind = .pen
    @State private var lineWidth: CGFloat = 4.0
    @State private var selectedPaperPattern: NOVAPaperPattern = .ruled
    @State private var selectedPaperTone: NOVAPaperTone = .ivory
    @State private var recognizedText: String = ""
    @State private var isRunningOCR = false
    @State private var statusBanner: String?

    #if os(iOS) && canImport(PencilKit)
    @State private var drawing: PKDrawing = PKDrawing()
    @State private var canvasReference = PencilCanvasController()
    #endif

    public enum DrawingToolKind: String, CaseIterable, Identifiable, Sendable {
        case pen
        case marker
        case pencil
        case eraser

        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .pen: return "Bút mực"
            case .marker: return "Bút nhớ"
            case .pencil: return "Bút chì"
            case .eraser: return "Tẩy"
            }
        }
        public var systemImage: String {
            switch self {
            case .pen: return "pencil.tip"
            case .marker: return "highlighter"
            case .pencil: return "pencil"
            case .eraser: return "eraser"
            }
        }
    }

    public init(pageID: UUID, deviceID: String) {
        self.pageID = pageID
        self.deviceID = deviceID
    }

    public var body: some View {
        VStack(spacing: 0) {
            drawingToolbar
            Divider()

            ZStack {
                PaperCanvasBackground(
                    pattern: selectedPaperPattern,
                    tone: selectedPaperTone,
                    lineSpacing: 28
                )

                #if os(iOS) && canImport(PencilKit)
                PencilKitCanvasRepresentable(
                    drawing: $drawing,
                    controller: canvasReference,
                    toolKind: selectedToolKind,
                    inkColorHex: selectedInkHex,
                    lineWidth: lineWidth,
                    onDrawingChanged: { updatedDrawing in
                        persistDrawing(updatedDrawing)
                    }
                )
                .background(Color.clear)
                #else
                NOVAEmptyStateView(
                    systemImage: "applepencil.and.scribble",
                    title: "Apple Pencil Canvas",
                    message: "PencilKit handwriting canvas is active on iPhone and iPadOS devices."
                )
                #endif
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if !recognizedText.isEmpty || statusBanner != nil {
                Divider()
                bottomInspectorBar
            }
        }
        .navigationTitle(notePage?.title ?? "Bản vẽ viết tay")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear(perform: loadDrawing)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                #if os(iOS) && canImport(PencilKit)
                Button {
                    canvasReference.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                Button {
                    canvasReference.redo()
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                }
                Button {
                    runVisionOCR()
                } label: {
                    Label("Quét OCR", systemImage: "text.viewfinder")
                }
                .disabled(isRunningOCR)
                #endif
            }
        }
    }

    private var drawingToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NOVASpacing.sm) {
                // Tool selector matching the top floating pen bar in design reference
                ForEach(DrawingToolKind.allCases) { tool in
                    Button {
                        selectedToolKind = tool
                    } label: {
                        Image(systemName: tool.systemImage)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(selectedToolKind == tool ? .white : NOVAColors.inkPrimary)
                            .frame(width: 36, height: 36)
                            .background(
                                Circle()
                                    .fill(selectedToolKind == tool ? NOVAColors.primaryAccent : NOVAColors.secondarySurface)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tool.title)
                }

                Divider().frame(height: 22)

                // Vivid color dots matching design spec
                HStack(spacing: NOVASpacing.xs) {
                    ForEach(NOVAColors.inkPaletteHexes, id: \.self) { hex in
                        Button {
                            selectedInkHex = hex
                            if selectedToolKind == .eraser {
                                selectedToolKind = .pen
                            }
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 24, height: 24)
                                .overlay(
                                    Circle()
                                        .strokeBorder(.white, lineWidth: selectedInkHex == hex ? 2.5 : 0)
                                )
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color(hex: hex), lineWidth: selectedInkHex == hex ? 1.5 : 0)
                                        .padding(-2)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().frame(height: 22)

                Picker("Nền giấy", selection: $selectedPaperPattern) {
                    ForEach(NOVAPaperPattern.allCases) { pattern in
                        Text(pattern.displayName).tag(pattern)
                    }
                }
                .pickerStyle(.menu)
                .font(NOVATypography.caption)

                Picker("Tông giấy", selection: $selectedPaperTone) {
                    ForEach(NOVAPaperTone.allCases) { tone in
                        Text(tone.displayName).tag(tone)
                    }
                }
                .pickerStyle(.menu)
                .font(NOVATypography.caption)
            }
            .padding(.horizontal, NOVASpacing.md)
            .padding(.vertical, NOVASpacing.xs)
        }
        .background(NOVAColors.elevatedSurface)
    }

    private var bottomInspectorBar: some View {
        HStack(spacing: NOVASpacing.sm) {
            if let statusBanner {
                NOVABadge(statusBanner, systemImage: "checkmark.circle", tint: NOVAColors.masterySage)
            }
            if !recognizedText.isEmpty {
                Text("OCR: \(recognizedText)")
                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(.horizontal, NOVASpacing.md)
        .padding(.vertical, NOVASpacing.xs)
        .background(NOVAColors.elevatedSurface)
    }

    private func loadDrawing() {
        let targetID = pageID
        let descriptor = FetchDescriptor<NotePage>(
            predicate: #Predicate<NotePage> { $0.id == targetID && $0.isSoftDeleted == false }
        )
        guard let page = try? modelContext.fetch(descriptor).first else { return }
        self.notePage = page
        if let template = page.paperTemplate {
            selectedPaperPattern = NOVAPaperPattern(rawValue: template.styleRaw) ?? .ruled
            selectedPaperTone = NOVAPaperTone(rawValue: template.paperToneRaw) ?? .ivory
        }

        let service = DrawingService(context: modelContext, deviceID: deviceID)
        do {
            let doc = try service.fetchOrCreateDrawing(for: page)
            self.drawingDoc = doc
            self.recognizedText = doc.ocrExtractedText
            #if os(iOS) && canImport(PencilKit)
            if let data = try service.loadDrawingData(for: doc),
               let loaded = try? PKDrawing(data: data) {
                self.drawing = loaded
            }
            #endif
        } catch {
            statusBanner = error.localizedDescription
        }
    }

    #if os(iOS) && canImport(PencilKit)
    private func persistDrawing(_ updated: PKDrawing) {
        guard let drawingDoc else { return }
        let service = DrawingService(context: modelContext, deviceID: deviceID)
        do {
            let data = updated.dataRepresentation()
            try service.saveDrawingData(
                data,
                strokeCount: updated.strokes.count,
                canvasSize: updated.bounds.size == .zero ? CGSize(width: 768, height: 1024) : updated.bounds.size,
                for: drawingDoc
            )
            statusBanner = "Đã lưu nét vẽ (\(updated.strokes.count) nét)"
        } catch {
            statusBanner = error.localizedDescription
        }
    }

    private func runVisionOCR() {
        guard let drawingDoc else { return }
        let bounds = drawing.bounds.isEmpty ? CGRect(x: 0, y: 0, width: 768, height: 1024) : drawing.bounds.insetBy(dx: -24, dy: -24)
        let rendered = drawing.image(from: bounds, scale: 2.0)
        guard let cgImage = rendered.cgImage else {
            statusBanner = "Chưa có nét chữ để nhận diện"
            return
        }
        isRunningOCR = true
        statusBanner = "Đang nhận diện chữ viết tay…"
        Task {
            do {
                let text = try await DrawingService.recognizeHandwriting(from: cgImage)
                await MainActor.run {
                    let service = DrawingService(context: modelContext, deviceID: deviceID)
                    try? service.saveRecognizedOCRText(text, for: drawingDoc)
                    self.recognizedText = text.isEmpty ? "Không tìm thấy chữ viết tay" : text
                    self.statusBanner = "Đã lưu chữ OCR vào tìm kiếm"
                    self.isRunningOCR = false
                }
            } catch {
                await MainActor.run {
                    self.statusBanner = "Lỗi OCR: \(error.localizedDescription)"
                    self.isRunningOCR = false
                }
            }
        }
    }
    #endif
}

#if os(iOS) && canImport(PencilKit)
@MainActor
final class PencilCanvasController {
    weak var canvasView: PKCanvasView?

    func undo() {
        canvasView?.undoManager?.undo()
    }

    func redo() {
        canvasView?.undoManager?.redo()
    }
}

private struct PencilKitCanvasRepresentable: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    let controller: PencilCanvasController
    let toolKind: DrawingCanvasView.DrawingToolKind
    let inkColorHex: String
    let lineWidth: CGFloat
    let onDrawingChanged: (PKDrawing) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput
        canvas.drawing = drawing
        canvas.delegate = context.coordinator
        controller.canvasView = canvas
        applyTool(to: canvas)
        return canvas
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        if uiView.drawing.dataRepresentation() != drawing.dataRepresentation() {
            context.coordinator.isUpdatingProgrammatically = true
            uiView.drawing = drawing
            context.coordinator.isUpdatingProgrammatically = false
        }
        applyTool(to: uiView)
    }

    private func applyTool(to canvas: PKCanvasView) {
        let uiColor = UIColor(Color(hex: inkColorHex))
        switch toolKind {
        case .pen:
            canvas.tool = PKInkingTool(.pen, color: uiColor, width: lineWidth)
        case .marker:
            canvas.tool = PKInkingTool(.marker, color: uiColor.withAlphaComponent(0.45), width: lineWidth * 4)
        case .pencil:
            canvas.tool = PKInkingTool(.pencil, color: uiColor, width: lineWidth)
        case .eraser:
            canvas.tool = PKEraserTool(.vector)
        }
    }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilKitCanvasRepresentable
        var isUpdatingProgrammatically = false

        init(parent: PencilKitCanvasRepresentable) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !isUpdatingProgrammatically else { return }
            let current = canvasView.drawing
            parent.drawing = current
            parent.onDrawingChanged(current)
        }
    }
}
#endif
