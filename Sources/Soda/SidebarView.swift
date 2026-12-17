import SodaCore
import SwiftUI

struct SidebarView: View {
    let session: DocumentSession

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let root = session.rootFolder {
                HStack {
                    Text(root.lastPathComponent)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        session.refreshFolder()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Refresh folder")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            if session.folderEntries.isEmpty {
                ContentUnavailableView(
                    "No Markdown Files",
                    systemImage: "doc.text",
                    description: Text("Open a folder or drop a .md file.")
                )
            } else {
                List(session.folderEntries, children: \.children, selection: Binding(
                    get: { session.currentFile },
                    set: { newValue in
                        if let url = newValue, FolderScanner.isMarkdownFile(url) {
                            session.selectSidebarFile(url)
                        }
                    }
                )) { entry in
                    Label(entry.name, systemImage: entry.isDirectory ? "folder" : "doc.text")
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .tag(entry.url)
                }
                .listStyle(.sidebar)
            }
        }
    }
}
