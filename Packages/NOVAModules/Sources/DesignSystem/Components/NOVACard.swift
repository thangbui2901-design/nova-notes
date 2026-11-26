import SwiftUI

/// Elevated NOVA surface container with crisp hairline border and subtle depth.
public struct NOVACard<Content: View>: View {
    private let padding: CGFloat
    private let isAIGenerated: Bool
    private let content: () -> Content

    public init(
        padding: CGFloat = NOVASpacing.md,
        isAIGenerated: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.isAIGenerated = isAIGenerated
        self.content = content
    }

    public var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: NOVARadius.lg, style: .continuous)
                    .fill(isAIGenerated ? NOVAColors.aiSurfaceTint : NOVAColors.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NOVARadius.lg, style: .continuous)
                    .strokeBorder(
                        isAIGenerated ? NOVAColors.aiAccent.opacity(0.35) : NOVAColors.hairlineBorder,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: NOVAElevation.cardShadowColor,
                radius: NOVAElevation.cardShadowRadius,
                x: 0,
                y: NOVAElevation.cardShadowY
            )
    }
}
