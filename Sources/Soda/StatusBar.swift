import SodaCore
import SodaUI
import SwiftUI

struct StatusBar: View {
    let model: WindowModel
    let palette: ThemePalette

    @State private var wordCount: Int = 0
    @State private var modifiedDate: Date?

    private struct FileSnapshot: Equatable {
        let file: URL
        let parseRevision: UInt64
        let savedRevision: UInt64
    }

    var body: some View {
        let session = model.session
        if let file = session.currentFile {
            HStack(spacing: 12) {
                Text(wordCount == 1 ? "1 word" : "\(wordCount.formatted()) words")
                    .monospacedDigit()
                Spacer()
                if let updateVersion = UpdaterController.shared.availableUpdateVersion {
                    Button {
                        UpdaterController.shared.checkForUpdates()
                    } label: {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(palette.accent.color)
                                .frame(width: 6, height: 6)
                            Text("Update \(updateVersion)")
                        }
                        .foregroundStyle(palette.accent.color)
                    }
                    .buttonStyle(.plain)
                    .help("Install Soda \(updateVersion)")
                    .accessibilityLabel("Update available, version \(updateVersion)")
                }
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
            .task(id: FileSnapshot(file: file, parseRevision: session.parseRevision, savedRevision: session.lastSavedRevision)) {
                let source = session.rawSource
                let worker = Task.detached(priority: .utility) { () -> (Int, Date?) in
                    let (_, bodyText) = Frontmatter.split(source)
                    let count = WordCount.count(bodyText)
                    var refreshed = file
                    refreshed.removeCachedResourceValue(forKey: .contentModificationDateKey)
                    let modified = try? refreshed.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    return (count, modified)
                }
                let (count, modified) = await withTaskCancellationHandler {
                    await worker.value
                } onCancel: {
                    worker.cancel()
                }
                guard !Task.isCancelled else { return }
                wordCount = count
                modifiedDate = modified
            }
        }
    }
}
