import AppKit
import SwiftUI

struct HoverCopyButton: View {
    let isVisible: Bool
    let helpText: String
    let text: () -> String

    @Environment(\.reader) private var reader
    @State private var copied = false

    var body: some View {
        if isVisible || copied {
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text(), forType: .string)
                copied = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.2))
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
