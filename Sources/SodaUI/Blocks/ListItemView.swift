import SodaCore
import SwiftUI

struct ListItemView: View {
    let item: MarkdownListItem
    let marker: String

    @Environment(\.reader) private var reader

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let checkbox = item.checkbox {
                checkboxView(checkbox)
            } else {
                Text(marker)
                    .font(reader.typography.listMarkerFont(scale: fontScale))
                    .foregroundStyle(palette.secondaryText.color)
                    .frame(minWidth: 16, alignment: .trailing)
            }

            VStack(alignment: .leading, spacing: 6 * fontScale) {
                ForEach(item.blocks) { child in
                    BlockView(block: child)
                }
            }
            .foregroundStyle(item.checkbox?.isChecked == true ? palette.secondaryText.color : palette.text.color)
        }
        .padding(.leading, 4)
    }

    @ViewBuilder
    private func checkboxView(_ checkbox: TaskCheckbox) -> some View {
        let icon = Image(systemName: checkbox.isChecked ? "checkmark.square.fill" : "square")
            .font(reader.typography.checkboxFont(scale: fontScale))
            .foregroundStyle(checkbox.isChecked ? palette.accent.color : palette.secondaryText.color)
            .frame(minWidth: 24, minHeight: 24)
            .contentShape(Rectangle())
        let itemText = item.blocks
            .map(\.plainText)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let label = itemText.isEmpty ? "Task" : itemText
        let value = checkbox.isChecked ? "Checked" : "Unchecked"

        if let onToggle = reader.onToggleCheckbox {
            Button {
                onToggle(checkbox.sourceLine)
            } label: {
                icon
            }
            .buttonStyle(.plain)
            .help(checkbox.isChecked ? "Mark incomplete" : "Mark complete")
            .accessibilityLabel(label)
            .accessibilityValue(value)
        } else {
            icon
                .accessibilityLabel(label)
                .accessibilityValue(value)
        }
    }
}
