import SwiftUI

public enum NOVAButtonVariant: Sendable {
    case primary
    case secondary
    case ai
    case ghost
    case destructive
}

public struct NOVAButtonStyle: ButtonStyle {
    private let variant: NOVAButtonVariant
    private let isFullWidth: Bool

    public init(variant: NOVAButtonVariant = .primary, isFullWidth: Bool = false) {
        self.variant = variant
        self.isFullWidth = isFullWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NOVATypography.cardTitle)
            .padding(.horizontal, NOVASpacing.md)
            .frame(minHeight: NOVASpacing.minimumHitTarget)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .foregroundStyle(foregroundColor)
            .background(
                RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                    .fill(backgroundColor.opacity(configuration.isPressed ? 0.82 : 1.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NOVARadius.md, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: variant == .secondary ? 1 : 0)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary, .ai, .destructive: return .white
        case .secondary: return NOVAColors.inkPrimary
        case .ghost: return NOVAColors.primaryAccent
        }
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary: return NOVAColors.primaryAccent
        case .secondary: return NOVAColors.elevatedSurface
        case .ai: return NOVAColors.aiAccent
        case .ghost: return .clear
        case .destructive: return NOVAColors.urgentCoral
        }
    }

    private var borderColor: Color {
        variant == .secondary ? NOVAColors.hairlineBorder : .clear
    }
}
