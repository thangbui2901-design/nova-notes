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
            .padding(.horizontal, NOVASpacing.md + 2)
            .frame(minHeight: NOVASpacing.minimumHitTarget)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .foregroundStyle(foregroundColor)
            .background(backgroundShape(isPressed: configuration.isPressed))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(borderColor, lineWidth: variant == .secondary ? 1 : 0)
            )
            .shadow(
                color: variant == .primary || variant == .ai ? NOVAColors.primaryAccent.opacity(0.24) : .clear,
                radius: 10,
                x: 0,
                y: 4
            )
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }

    @ViewBuilder
    private func backgroundShape(isPressed: Bool) -> some View {
        switch variant {
        case .primary:
            Capsule(style: .continuous)
                .fill(NOVAColors.primaryGradient)
                .opacity(isPressed ? 0.85 : 1.0)
        case .ai:
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [NOVAColors.aiAccent, NOVAColors.primaryAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .opacity(isPressed ? 0.85 : 1.0)
        case .secondary:
            Capsule(style: .continuous)
                .fill(NOVAColors.elevatedSurface.opacity(isPressed ? 0.85 : 1.0))
        case .ghost:
            Capsule(style: .continuous)
                .fill(Color.clear)
        case .destructive:
            Capsule(style: .continuous)
                .fill(NOVAColors.urgentCoral.opacity(isPressed ? 0.85 : 1.0))
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary, .ai, .destructive: return .white
        case .secondary: return NOVAColors.inkPrimary
        case .ghost: return NOVAColors.primaryAccent
        }
    }

    private var borderColor: Color {
        variant == .secondary ? NOVAColors.hairlineBorder : .clear
    }
}
