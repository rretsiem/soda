import SodaCore
import SodaUI
import SwiftUI

struct ChangePill<Accessory: View>: View {
    let change: ChangeSet
    let palette: ThemePalette
    let onJump: (String) -> Void
    let onDismiss: () -> Void
    @ViewBuilder let accessory: () -> Accessory

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var label: String {
        switch change.changedIDs.count {
        case 0:
            "Updated"
        case 1:
            "Updated · 1 block changed"
        case let count:
            "Updated · \(count) blocks changed"
        }
    }

    private var firstChangedID: String? {
        change.changedIDs.first
    }

    var body: some View {
        let content = HStack(spacing: 8) {
            Button {
                if let firstChangedID {
                    onJump(firstChangedID)
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(palette.accent.color)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(label)
                        .monospacedDigit()
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(palette.text.color)
            .disabled(firstChangedID == nil)
            .accessibilityLabel(label)
            .accessibilityHint(firstChangedID == nil ? "" : "Scrolls to the first changed block")

            accessory()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)

        Group {
            if reduceTransparency {
                content
                    .background(palette.codeBackground.color, in: .capsule)
                    .overlay {
                        Capsule()
                            .strokeBorder(palette.border.color, lineWidth: 1)
                    }
            } else {
                content
                    .glassEffect(.regular, in: .capsule)
            }
        }
        .task(id: change.token) {
            AccessibilityNotification.Announcement(label).post()
            do {
                try await Task.sleep(for: .seconds(4))
            } catch {
                return
            }
            onDismiss()
        }
    }
}

extension ChangePill where Accessory == EmptyView {
    init(
        change: ChangeSet,
        palette: ThemePalette,
        onJump: @escaping (String) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.change = change
        self.palette = palette
        self.onJump = onJump
        self.onDismiss = onDismiss
        self.accessory = { EmptyView() }
    }
}
