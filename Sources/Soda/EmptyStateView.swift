import SodaCore
import SodaUI
import SwiftUI

struct EmptyStateView: View {
    let model: WindowModel
    let palette: ThemePalette

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 42, weight: .ultraLight))
                .foregroundStyle(palette.secondaryText.color)

            VStack(spacing: 6) {
                Text("Soda")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(palette.text.color)
                Text("Drop a Markdown file or folder here, or open one.")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondaryText.color)
            }

            Button("Open File or Folder…") {
                model.presentOpenPanel()
            }
            .keyboardShortcut("o", modifiers: .command)
            .buttonStyle(.borderedProminent)

            if !model.session.recentFiles.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Recent")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondaryText.color)
                        .padding(.bottom, 2)

                    ForEach(model.session.recentFiles, id: \.self) { url in
                        Button {
                            model.open(url)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "doc.text")
                                    .foregroundStyle(palette.secondaryText.color)
                                Text(url.lastPathComponent)
                                    .foregroundStyle(palette.text.color)
                                Spacer()
                                Text(url.deletingLastPathComponent().lastPathComponent)
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.secondaryText.color)
                            }
                            .font(.system(size: 13))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 360)
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
