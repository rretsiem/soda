import SodaCore
import SwiftUI

struct TableBlockView: View {
    let blockID: String
    let headers: [AttributedString]
    let alignments: [ColumnAlignment]
    let rows: [[AttributedString]]

    @Environment(\.reader) private var reader

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    private var columnCount: Int {
        max(headers.count, rows.map(\.count).max() ?? 0)
    }

    var body: some View {
        let cellFontSize = Typography.tableSize * fontScale
        let headerFont = reader.typography.tableHeaderFont(scale: fontScale)
        let cellFont = reader.typography.tableCellFont(scale: fontScale)
        let lineHeight = reader.typography.tableLineHeight

        ScrollView(.horizontal, showsIndicators: true) {
            Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ForEach(0..<columnCount, id: \.self) { col in
                        let cell = col < headers.count ? headers[col] : AttributedString()
                        InlineText(cell, runID: "\(blockID)/h/\(col)", fontSize: cellFontSize)
                            .font(headerFont)
                            .lineHeight(.multiple(factor: lineHeight))
                                .multilineTextAlignment(textAlignment(for: col))
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(minWidth: 90, maxWidth: .infinity, alignment: frameAlignment(for: col))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .overlay(alignment: .trailing) {
                                    if col < columnCount - 1 {
                                        Rectangle().fill(palette.border.color.opacity(0.65)).frame(width: 1)
                                    }
                                }
                        }
                    }
                    .background(palette.codeBackground.color)

                    Rectangle()
                        .fill(palette.border.color)
                        .frame(height: 1)
                        .gridCellUnsizedAxes(.horizontal)

                    ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                        GridRow {
                            ForEach(0..<columnCount, id: \.self) { col in
                                let cell = col < row.count ? row[col] : AttributedString()
                                InlineText(cell, runID: "\(blockID)/r\(rowIndex)/c\(col)", fontSize: cellFontSize)
                                    .font(cellFont)
                                    .lineHeight(.multiple(factor: lineHeight))
                                    .multilineTextAlignment(textAlignment(for: col))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(minWidth: 90, maxWidth: .infinity, alignment: frameAlignment(for: col))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .overlay(alignment: .trailing) {
                                        if col < columnCount - 1 {
                                            Rectangle().fill(palette.border.color.opacity(0.45)).frame(width: 1)
                                        }
                                    }
                            }
                        }
                        .background(rowIndex.isMultiple(of: 2) ? Color.clear : palette.codeBackground.color.opacity(0.42))

                        if rowIndex < rows.count - 1 {
                            Rectangle()
                                .fill(palette.border.color.opacity(0.55))
                                .frame(height: 1)
                                .gridCellUnsizedAxes(.horizontal)
                        }
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(palette.border.color, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .modifier(HoverOverlayModifier(alignment: .topTrailing, padding: 6) { isHovering in
            HoverCopyButton(isVisible: isHovering, helpText: "Copy table as Markdown") {
                markdownRepresentation()
            }
        })
    }

    private func markdownRepresentation() -> String {
        func line(for cells: [AttributedString]) -> String {
            let values = (0..<columnCount).map { col in
                let raw = col < cells.count ? String(cells[col].characters) : ""
                return raw.replacingOccurrences(of: "|", with: "\\|")
            }
            return "| " + values.joined(separator: " | ") + " |"
        }

        let separator = "| " + (0..<columnCount).map { col in
            switch alignment(for: col) {
            case .leading: ":---"
            case .center: ":---:"
            case .trailing: "---:"
            }
        }.joined(separator: " | ") + " |"

        return ([line(for: headers), separator] + rows.map(line(for:))).joined(separator: "\n")
    }

    private func alignment(for column: Int) -> ColumnAlignment {
        column < alignments.count ? alignments[column] : .leading
    }

    private func textAlignment(for column: Int) -> TextAlignment {
        switch alignment(for: column) {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private func frameAlignment(for column: Int) -> Alignment {
        switch alignment(for: column) {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}
