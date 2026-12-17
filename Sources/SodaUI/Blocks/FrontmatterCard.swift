import SodaCore
import SwiftUI

public struct FrontmatterCard: View {
    let frontmatter: Frontmatter

    @Environment(\.reader) private var reader
    @State private var isExpanded = false

    public init(frontmatter: Frontmatter) {
        self.frontmatter = frontmatter
    }

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    private var titleValue: String? {
        let value = frontmatter.fields.first { $0.key.lowercased() == "title" }?.value
        return (value?.isEmpty == false) ? value : nil
    }

    private var fieldCountLabel: String {
        let count = frontmatter.fields.count
        return count == 1 ? "1 field" : "\(count) fields"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11 * fontScale, weight: .semibold))
                        .foregroundStyle(palette.secondaryText.color)
                        .frame(width: 12)
                    Text(titleValue ?? fieldCountLabel)
                        .font(.system(size: 13 * fontScale, weight: titleValue == nil ? .regular : .medium, design: reader.typography.fontStyle.design))
                        .foregroundStyle(titleValue == nil ? palette.secondaryText.color : palette.text.color)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 8)
                    if titleValue != nil {
                        Text(fieldCountLabel)
                            .font(.system(size: 12 * fontScale, design: reader.typography.fontStyle.design))
                            .foregroundStyle(palette.secondaryText.color)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Document metadata, \(fieldCountLabel)")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                Rectangle()
                    .fill(palette.border.color)
                    .frame(height: 1)

                Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 6) {
                    ForEach(Array(frontmatter.fields.enumerated()), id: \.offset) { _, field in
                        GridRow {
                            Text(field.key)
                                .font(.system(size: 13 * fontScale, weight: .medium, design: reader.typography.fontStyle.design))
                                .foregroundStyle(palette.secondaryText.color)
                            Text(field.value)
                                .font(.system(size: 13 * fontScale, design: reader.typography.fontStyle.design))
                                .foregroundStyle(palette.text.color)
                                .fixedSize(horizontal: false, vertical: true)
                                .gridColumnAlignment(.leading)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(palette.codeBackground.color)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(palette.border.color, lineWidth: 1)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
