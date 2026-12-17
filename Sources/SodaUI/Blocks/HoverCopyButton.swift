import AppKit
import SwiftUI

/// Isolates hover state inside its own ViewModifier so hovering a large code block or table
/// does not re-evaluate the wrapped block's body.
struct HoverOverlayModifier<Overlay: View>: ViewModifier {
    let alignment: Alignment
    let padding: CGFloat
    @ViewBuilder let overlay: (_ isHovering: Bool) -> Overlay

    @State private var isHovering = false

    func body(content: Content) -> some View {
        ZStack(alignment: alignment) {
            content
            overlay(isHovering)
                .padding(padding)
        }
        .onHover { isHovering = $0 }
    }
}

struct HoverCopyButton: View {
    let isVisible: Bool
    let helpText: String
    let text: () -> String

    @Environment(\.reader) private var reader
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        if isVisible || copied {
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text(), forType: .string)
                copied = true
                resetTask?.cancel()
                resetTask = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.2))
                    guard !Task.isCancelled else { return }
                    copied = false
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(reader.typography.chromeIconFont())
                    .foregroundStyle(copied ? reader.palette.accent.color : reader.palette.secondaryText.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .frame(minWidth: 24, minHeight: 24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(helpText)
        }
    }
}
