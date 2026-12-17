import SodaCore
import SwiftUI

struct CalloutView: View {
    let kind: CalloutKind
    let blocks: [MarkdownBlock]

    @Environment(\.reader) private var reader

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 2)
                .fill(reader.palette.accent.color.opacity(0.65))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 10 * reader.fontScale) {
                ForEach(blocks) { child in
                    BlockView(block: child)
                }
            }
            .foregroundStyle(reader.palette.secondaryText.color)
        }
        .padding(.vertical, 2)
    }
}
