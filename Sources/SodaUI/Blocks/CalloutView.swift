import SodaCore
import SwiftUI

struct CalloutView: View {
    let kind: CalloutKind
    let blocks: [MarkdownBlock]

    @Environment(\.reader) private var reader

    var body: some View {
        let colors = CalloutPalette.colors(for: kind, scheme: reader.scheme)
        let tint = RGBA(r: colors.rail.r, g: colors.rail.g, b: colors.rail.b, a: colors.tintAlpha)
            .composited(over: reader.palette.background)

        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(colors.rail.color)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 8 * reader.fontScale) {
                HStack(spacing: 6) {
                    Image(systemName: kind.symbolName)
                        .font(.system(size: 14 * reader.fontScale, weight: .semibold))
                        .accessibilityHidden(true)
                    Text(kind.label)
                        .font(.system(size: 14 * reader.fontScale, weight: .bold, design: reader.typography.fontStyle.design))
                }
                .foregroundStyle(colors.title.color)

                if !blocks.isEmpty {
                    VStack(alignment: .leading, spacing: 8 * reader.fontScale) {
                        ForEach(blocks) { child in
                            BlockView(block: child)
                        }
                    }
                    .foregroundStyle(reader.palette.text.color)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .background(tint.color)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(kind.label) callout")
    }
}
