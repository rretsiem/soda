import SodaCore
import SwiftUI

struct OutlineInspector: View {
    let model: WindowModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Outline")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

            if model.session.parsed.outline.isEmpty {
                ContentUnavailableView(
                    "No Headings",
                    systemImage: "list.bullet.indent",
                    description: Text("Headings in this document appear here.")
                )
            } else {
                List(model.session.parsed.outline) { heading in
                    Button {
                        model.scrollTarget = heading.id
                    } label: {
                        Text(heading.title)
                            .font(.system(size: heading.level <= 2 ? 13 : 12, weight: heading.level == 1 ? .semibold : .regular))
                            .foregroundStyle(heading.level == 1 ? .primary : .secondary)
                            .lineLimit(1)
                            .padding(.leading, CGFloat(max(0, heading.level - 1)) * 12)
                            .frame(minWidth: 24, maxWidth: .infinity, minHeight: 24, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.sidebar)
            }
        }
    }
}
