import SwiftUI

/// Adaptive workspace container modifier adjusting horizontal margins for iPhone vs iPad.
public struct NOVAAdaptiveContainerModifier: ViewModifier {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    private let maxReadableWidth: CGFloat

    public init(maxReadableWidth: CGFloat = 1120) {
        self.maxReadableWidth = maxReadableWidth
    }

    public func body(content: Content) -> some View {
        content
            .frame(maxWidth: maxReadableWidth, alignment: .leading)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private var horizontalPadding: CGFloat {
        #if os(iOS)
        return horizontalSizeClass == .regular ? NOVASpacing.lg : NOVASpacing.md
        #else
        return NOVASpacing.lg
        #endif
    }
}

public extension View {
    func novaAdaptiveContainer(maxWidth: CGFloat = 1120) -> some View {
        modifier(NOVAAdaptiveContainerModifier(maxReadableWidth: maxWidth))
    }

    func novaCanvasSurface() -> some View {
        self.background(NOVAColors.canvasBackground.ignoresSafeArea())
    }
}
