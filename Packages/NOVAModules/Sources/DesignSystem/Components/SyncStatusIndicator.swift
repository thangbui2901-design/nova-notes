import SwiftUI
import AppCore

/// Non-blocking iCloud synchronization indicator supporting all 5 mandatory sync states.
public struct SyncStatusIndicator: View {
    private let snapshot: SyncStatusSnapshot
    @State private var isShowingPopover = false

    public init(snapshot: SyncStatusSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        Button {
            isShowingPopover.toggle()
        } label: {
            HStack(spacing: NOVASpacing.xs) {
                Image(systemName: snapshot.state.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(stateTint)
                    .symbolEffect(.pulse, isActive: snapshot.state == .syncing)

                Text(snapshot.state.displayTitle)
                    .font(NOVATypography.caption)
                    .foregroundStyle(NOVAColors.inkPrimary)

                if totalPendingCount > 0 {
                    Text("\(totalPendingCount)")
                        .font(NOVATypography.micro)
                        .foregroundStyle(stateTint)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(stateTint.opacity(0.14)))
                }
            }
            .padding(.horizontal, NOVASpacing.sm)
            .padding(.vertical, NOVASpacing.xs)
            .background(
                Capsule(style: .continuous)
                    .fill(NOVAColors.elevatedSurface)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(stateTint.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isShowingPopover, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: NOVASpacing.sm) {
                HStack(spacing: NOVASpacing.xs) {
                    Image(systemName: snapshot.state.systemImage)
                        .foregroundStyle(stateTint)
                    Text("iCloud Sync · \(snapshot.state.displayTitle)")
                        .font(NOVATypography.cardTitle)
                }

                Text(snapshot.statusDetail)
                    .font(NOVATypography.callout)
                    .foregroundStyle(NOVAColors.inkSecondary)

                Divider()

                Grid(alignment: .leading, horizontalSpacing: NOVASpacing.md, verticalSpacing: NOVASpacing.xs) {
                    GridRow {
                        Text("Mode")
                            .foregroundStyle(NOVAColors.inkSecondary)
                        Text(snapshot.isCloudKitEnabled ? "Private iCloud + Local" : "Local-First Offline")
                            .fontWeight(.medium)
                    }
                    GridRow {
                        Text("Pending Uploads")
                            .foregroundStyle(NOVAColors.inkSecondary)
                        Text("\(snapshot.pendingUploadCount)")
                            .monospacedDigit()
                    }
                    GridRow {
                        Text("Pending Downloads")
                            .foregroundStyle(NOVAColors.inkSecondary)
                        Text("\(snapshot.pendingDownloadCount)")
                            .monospacedDigit()
                    }
                    if let lastSync = snapshot.lastSuccessfulSyncAt {
                        GridRow {
                            Text("Last Synced")
                                .foregroundStyle(NOVAColors.inkSecondary)
                            Text(lastSync, style: .relative)
                        }
                    }
                }
                .font(NOVATypography.caption)
            }
            .padding(NOVASpacing.md)
            .frame(minWidth: 260)
            .presentationCompactAdaptation(.popover)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Synchronization status: \(snapshot.state.displayTitle)")
    }

    private var totalPendingCount: Int {
        snapshot.pendingUploadCount + snapshot.pendingDownloadCount
    }

    private var stateTint: Color {
        switch snapshot.state {
        case .synced: return NOVAColors.masterySage
        case .syncing: return NOVAColors.primaryAccent
        case .waitingForNetwork: return NOVAColors.inkSecondary
        case .pending: return NOVAColors.reviewAmber
        case .failed: return NOVAColors.urgentCoral
        }
    }
}
