import SodaCore
import SodaUI
import SwiftUI

struct StatusBar: View {
    let model: WindowModel
    let palette: ThemePalette

    @State private var modifiedDate: Date?

    private struct FileSnapshot: Equatable {
        let file: URL
        let source: String
    }

    var body: some View {
        let session = model.session
        if let file = session.currentFile {
            let (_, bodyText) = Frontmatter.split(session.rawSource)
            let words = WordCount.count(bodyText)

            HStack(spacing: 12) {
                Text(words == 1 ? "1 word" : "\(words.formatted()) words")
                    .monospacedDigit()
                Spacer()
                if let modifiedDate {
                    TimelineView(.periodic(from: .now, by: 30)) { _ in
                        Text("Modified \(modifiedDate.formatted(.relative(presentation: .named)))")
                            .monospacedDigit()
                    }
                    .help(modifiedDate.formatted(date: .abbreviated, time: .standard))
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(palette.secondaryText.color)
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
            .background(palette.background.color)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(palette.border.color)
                    .frame(height: 0.5)
            }
            .task(id: FileSnapshot(file: file, source: session.rawSource)) {
                var refreshed = file
                refreshed.removeCachedResourceValue(forKey: .contentModificationDateKey)
                modifiedDate = try? refreshed.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            }
        }
    }
}
