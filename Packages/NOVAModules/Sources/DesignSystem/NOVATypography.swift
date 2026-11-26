import SwiftUI

/// Dynamic Type-aware typography scale tuned for long-form study readability
/// and clean rendering of Vietnamese diacritics.
public enum NOVATypography {
    public static let displayTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
    public static let sectionTitle = Font.system(.title2, design: .rounded, weight: .semibold)
    public static let cardTitle = Font.system(.headline, design: .default, weight: .semibold)
    public static let body = Font.system(.body, design: .default, weight: .regular)
    public static let editorialBody = Font.system(.body, design: .serif, weight: .regular)
    public static let callout = Font.system(.callout, design: .default, weight: .regular)
    public static let caption = Font.system(.caption, design: .default, weight: .medium)
    public static let micro = Font.system(.caption2, design: .default, weight: .semibold)
    public static let mono = Font.system(.callout, design: .monospaced, weight: .regular)

    /// Extra vertical breathing room so stacked Vietnamese marks (e.g. ệ, ữ, ắ) never crowd adjacent lines.
    public static let comfortableLineSpacing: CGFloat = 5
    public static let compactLineSpacing: CGFloat = 3
}

public struct NOVATextStyleModifier: ViewModifier {
    private let font: Font
    private let color: Color
    private let lineSpacing: CGFloat

    public init(font: Font, color: Color = NOVAColors.inkPrimary, lineSpacing: CGFloat = NOVATypography.compactLineSpacing) {
        self.font = font
        self.color = color
        self.lineSpacing = lineSpacing
    }

    public func body(content: Content) -> some View {
        content
            .font(font)
            .foregroundStyle(color)
            .lineSpacing(lineSpacing)
    }
}

public extension View {
    func novaTextStyle(
        _ font: Font,
        color: Color = NOVAColors.inkPrimary,
        lineSpacing: CGFloat = NOVATypography.compactLineSpacing
    ) -> some View {
        modifier(NOVATextStyleModifier(font: font, color: color, lineSpacing: lineSpacing))
    }
}
