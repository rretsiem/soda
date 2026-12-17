import SodaCore
import SodaUI
import SwiftUI

struct BlockChrome: ViewModifier {
    let block: MarkdownBlock
    let highlightToken: UUID?

    @Environment(\.reader) private var reader
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHighlighted = false

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(reader.palette.accent.color.opacity(isHighlighted ? 0.14 : 0))
                    .padding(.horizontal, -8)
                    .padding(.vertical, -4)
            }
            .task(id: highlightToken) {
                guard highlightToken != nil else {
                    if isHighlighted {
                        setHighlighted(false, animated: true)
                    }
                    return
                }
                setHighlighted(true, animated: false)
                do {
                    try await Task.sleep(for: .seconds(3))
                } catch {
                    return
                }
                setHighlighted(false, animated: true)
            }
    }

    private func setHighlighted(_ value: Bool, animated: Bool) {
        if animated && !reduceMotion {
            withAnimation(.easeOut(duration: 0.4)) {
                isHighlighted = value
            }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                isHighlighted = value
            }
        }
    }
}
