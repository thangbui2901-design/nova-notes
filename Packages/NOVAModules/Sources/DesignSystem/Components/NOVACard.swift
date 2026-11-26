import SwiftUI

/// Soft rounded NOVA surface container matching the pastel lavender design language.
public struct NOVACard<Content: View>: View {
    private let padding: CGFloat
    private let isAIGenerated: Bool
    private let customBackground: Color?
    private let content: () -> Content

    public init(
        padding: CGFloat = NOVASpacing.md,
        isAIGenerated: Bool = false,
        background: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.isAIGenerated = isAIGenerated
        self.customBackground = background
        self.content = content
    }

    public var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: NOVARadius.xl, style: .continuous)
                    .fill(resolvedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NOVARadius.xl, style: .continuous)
                    .strokeBorder(
                        isAIGenerated ? NOVAColors.aiAccent.opacity(0.32) : NOVAColors.hairlineBorder.opacity(0.85),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: NOVAColors.primaryAccent.opacity(0.06),
                radius: 14,
                x: 0,
                y: 5
            )
    }

    private var resolvedFill: Color {
        if let customBackground { return customBackground }
        return isAIGenerated ? NOVAColors.aiSurfaceTint : NOVAColors.elevatedSurface
    }
}
