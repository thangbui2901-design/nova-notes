import SwiftUI

/// Purposeful empty state used when a subject, notebook, or deck has no records yet.
public struct NOVAEmptyStateView: View {
    private let systemImage: String
    private let title: String
    private let message: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(
        systemImage: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: NOVASpacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(NOVAColors.primaryAccent)
                .padding(NOVASpacing.md)
                .background(
                    Circle()
                        .fill(NOVAColors.primaryAccent.opacity(0.10))
                )

            VStack(spacing: NOVASpacing.xs) {
                Text(title)
                    .novaTextStyle(NOVATypography.sectionTitle)
                    .multilineTextAlignment(.center)

                Text(message)
                    .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(NOVAButtonStyle(variant: .primary))
                    .padding(.top, NOVASpacing.xs)
            }
        }
        .padding(NOVASpacing.xl)
        .frame(maxWidth: .infinity)
    }
}
