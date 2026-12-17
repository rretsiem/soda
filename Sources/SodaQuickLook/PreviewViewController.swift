import AppKit
import QuickLookUI
import SodaCore
import SodaUI
import SwiftUI

final class PreviewViewController: NSViewController, QLPreviewingController {
    override func loadView() {
        view = NSView()
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let parsed = try await Task.detached(priority: .userInitiated) {
            let source = try Self.readMarkdown(at: url)
            return ParsedMarkdown.parse(source)
        }.value

        let hostingView = NSHostingView(rootView: QuickLookMarkdownView(parsed: parsed))
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        view.subviews.forEach { $0.removeFromSuperview() }
        view.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: view.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    nonisolated private static func readMarkdown(at url: URL) throws -> String {
        let maxBytes = 2 * 1024 * 1024
        let truncationNote = "\n\n---\n*Preview truncated at 2 MB.*"
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        guard data.count > maxBytes else {
            return String(decoding: data, as: UTF8.self)
        }
        let slice = data.prefix(maxBytes)
        let end = utf8PrefixEnd(of: slice)
        return String(decoding: slice[..<end], as: UTF8.self) + truncationNote
    }

    // Drops a trailing incomplete UTF-8 sequence so truncation never inserts a replacement character.
    nonisolated private static func utf8PrefixEnd(of data: Data) -> Data.Index {
        var end = data.endIndex
        var continuations = 0
        while end > data.startIndex, continuations < 3, (data[end - 1] & 0xC0) == 0x80 {
            end -= 1
            continuations += 1
        }
        guard end > data.startIndex else { return data.startIndex }
        let lead = data[end - 1]
        let expected: Int
        if lead & 0x80 == 0 {
            expected = 1
        } else if lead & 0xE0 == 0xC0 {
            expected = 2
        } else if lead & 0xF0 == 0xE0 {
            expected = 3
        } else if lead & 0xF8 == 0xF0 {
            expected = 4
        } else {
            return data.endIndex
        }
        return (1 + continuations == expected) ? data.endIndex : (end - 1)
    }
}

private struct QuickLookMarkdownView: View {
    let parsed: ParsedMarkdown
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let context = ReaderContext(
            theme: .default,
            scheme: SchemeKind(colorScheme),
            baseDirectory: nil,
            mermaidEnabled: false,
            onToggleCheckbox: nil
        )
        ScrollView {
            MarkdownDocumentView(parsed: parsed)
                .frame(maxWidth: AppSettings.defaultReadingWidth.points, alignment: .leading)
                .padding(.horizontal, 40)
                .padding(.vertical, 36)
                .frame(maxWidth: .infinity)
        }
        .background(context.palette.background.color)
        .environment(\.reader, context)
    }
}
