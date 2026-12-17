import AppKit
import SodaCore
import SwiftUI

struct MarkdownDocumentView: View {
    let blocks: [MarkdownBlock]
    let baseDirectory: URL?
    let palette: ThemePalette
    let fontDesign: Font.Design
    let fontScale: Double
    let searchQuery: String
    let onToggleCheckbox: (Int) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 14 * fontScale) {
            ForEach(blocks) { block in
                MarkdownBlockView(
                    block: block,
                    baseDirectory: baseDirectory,
                    palette: palette,
                    fontDesign: fontDesign,
                    fontScale: fontScale,
                    searchQuery: searchQuery,
                    onToggleCheckbox: onToggleCheckbox
                )
                .id(block.id)
            }
        }
        .textSelection(.enabled)
        .foregroundStyle(palette.text)
        .tint(palette.accent)
    }
}

private struct MarkdownBlockView: View {
    let block: MarkdownBlock
    let baseDirectory: URL?
    let palette: ThemePalette
    let fontDesign: Font.Design
    let fontScale: Double
    let searchQuery: String
    let onToggleCheckbox: (Int) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch block {
        case .heading(_, let level, let content, _):
            headingView(level: level, content: content)

        case .paragraph(_, let content):
            Text(highlighted(content))
                .font(.system(size: 16 * fontScale, design: fontDesign))
                .lineSpacing(6 * fontScale)
                .fixedSize(horizontal: false, vertical: true)

        case .codeBlock(_, let language, let code):
            if language?.lowercased() == "mermaid" {
                MermaidBlockView(
                    source: code,
                    palette: palette,
                    colorScheme: colorScheme,
                    fontScale: fontScale
                )
            } else {
                CodeBlockView(
                    language: language,
                    code: code,
                    palette: palette,
                    colorScheme: colorScheme,
                    fontScale: fontScale
                )
            }

        case .blockQuote(_, let children):
            HStack(alignment: .top, spacing: 14) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(palette.accent.opacity(0.65))
                    .frame(width: 3)
                VStack(alignment: .leading, spacing: 10 * fontScale) {
                    ForEach(children) { child in
                        MarkdownBlockView(
                            block: child,
                            baseDirectory: baseDirectory,
                            palette: palette,
                            fontDesign: fontDesign,
                            fontScale: fontScale,
                            searchQuery: searchQuery,
                            onToggleCheckbox: onToggleCheckbox
                        )
                    }
                }
                .foregroundStyle(palette.secondaryText)
            }
            .padding(.vertical, 2)

        case .list(_, let ordered, let startIndex, let items):
            VStack(alignment: .leading, spacing: 8 * fontScale) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    ListItemView(
                        item: item,
                        marker: ordered ? "\(startIndex + index)." : "•",
                        baseDirectory: baseDirectory,
                        palette: palette,
                        fontDesign: fontDesign,
                        fontScale: fontScale,
                        searchQuery: searchQuery,
                        onToggleCheckbox: onToggleCheckbox
                    )
                }
            }

        case .table(_, let headers, let alignments, let rows):
            TableBlockView(
                headers: headers,
                alignments: alignments,
                rows: rows,
                palette: palette,
                fontDesign: fontDesign,
                fontScale: fontScale
            )

        case .thematicBreak:
            Rectangle()
                .fill(palette.border)
                .frame(height: 1)
                .padding(.vertical, 10)

        case .image(_, let source, let alt):
            MarkdownImageView(source: source, alt: alt, baseDirectory: baseDirectory, palette: palette)
        }
    }

    @ViewBuilder
    private func headingView(level: Int, content: AttributedString) -> some View {
        let size: CGFloat = switch level {
        case 1: 30
        case 2: 24
        case 3: 20
        case 4: 17
        case 5: 15
        default: 14
        }
        let topPad: CGFloat = switch level {
        case 1: 12
        case 2: 18
        case 3: 14
        default: 8
        }

        VStack(alignment: .leading, spacing: 6) {
            Text(highlighted(content))
                .font(.system(size: size * fontScale, weight: level <= 2 ? .bold : .semibold, design: fontDesign))
                .foregroundStyle(level == 6 ? palette.secondaryText : palette.text)
                .fixedSize(horizontal: false, vertical: true)
            if level == 1 || level == 2 {
                Rectangle()
                    .fill(palette.border)
                    .frame(height: 1)
            }
        }
        .padding(.top, topPad)
    }

    private func highlighted(_ input: AttributedString) -> AttributedString {
        guard !searchQuery.isEmpty else { return input }
        var copy = input
        let query = searchQuery.lowercased()
        let plain = String(copy.characters).lowercased()
        var searchStart = plain.startIndex
        while let matchRange = plain.range(of: query, range: searchStart..<plain.endIndex) {
            if let lower = AttributedString.Index(matchRange.lowerBound, within: copy),
               let upper = AttributedString.Index(matchRange.upperBound, within: copy) {
                copy[lower..<upper].backgroundColor = Color.yellow.opacity(0.45)
            }
            searchStart = matchRange.upperBound
        }
        return copy
    }
}

private struct ListItemView: View {
    let item: MarkdownListItem
    let marker: String
    let baseDirectory: URL?
    let palette: ThemePalette
    let fontDesign: Font.Design
    let fontScale: Double
    let searchQuery: String
    let onToggleCheckbox: (Int) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let checkbox = item.checkbox {
                Button {
                    onToggleCheckbox(checkbox.sourceLine)
                } label: {
                    Image(systemName: checkbox.isChecked ? "checkmark.square.fill" : "square")
                        .font(.system(size: 15 * fontScale))
                        .foregroundStyle(checkbox.isChecked ? palette.accent : palette.secondaryText)
                }
                .buttonStyle(.plain)
                .help(checkbox.isChecked ? "Mark incomplete" : "Mark complete")
                .accessibilityLabel(checkbox.isChecked ? "Completed task" : "Incomplete task")
            } else {
                Text(marker)
                    .font(.system(size: 15 * fontScale, weight: .medium, design: fontDesign))
                    .foregroundStyle(palette.secondaryText)
                    .frame(minWidth: 16, alignment: .trailing)
            }

            VStack(alignment: .leading, spacing: 6 * fontScale) {
                ForEach(item.blocks) { child in
                    MarkdownBlockView(
                        block: child,
                        baseDirectory: baseDirectory,
                        palette: palette,
                        fontDesign: fontDesign,
                        fontScale: fontScale,
                        searchQuery: searchQuery,
                        onToggleCheckbox: onToggleCheckbox
                    )
                }
            }
            .opacity(item.checkbox?.isChecked == true ? 0.6 : 1.0)
        }
        .padding(.leading, 4)
    }
}

private struct CodeBlockView: View {
    let language: String?
    let code: String
    let palette: ThemePalette
    let colorScheme: ColorScheme
    let fontScale: Double

    @State private var isHovering = false
    @State private var copied = false
    @State private var cachedHighlight: AttributedString?

    private var isDiff: Bool {
        let lang = language?.lowercased() ?? ""
        return lang == "diff" || lang == "patch"
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(.horizontal, showsIndicators: true) {
                if isDiff {
                    diffBody
                } else {
                    Text(cachedHighlight ?? AttributedString(code))
                        .font(.system(size: 13.5 * fontScale, design: .monospaced))
                        .lineSpacing(4 * fontScale)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(palette.codeBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(palette.border, lineWidth: 1)
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack(spacing: 8) {
                if let language {
                    Text(language)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.secondaryText)
                }
                if isHovering || copied {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(code, forType: .string)
                        copied = true
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(1.2))
                            copied = false
                        }
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundStyle(copied ? palette.accent : palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help("Copy code")
                }
            }
            .padding(8)
        }
        .onHover { isHovering = $0 }
        .task(id: "\(language ?? ""):\(colorScheme == .dark):\(code)") {
            guard !isDiff else { return }
            cachedHighlight = highlightedCode
        }
    }

    private var diffBody: some View {
        let tokens = SyntaxHighlighter.highlight(code, language: language)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                let display = token.text.hasSuffix("\n") ? String(token.text.dropLast()) : token.text
                Text(display.isEmpty ? " " : display)
                    .font(.system(size: 13.5 * fontScale, design: .monospaced))
                    .foregroundStyle(color(for: token.kind))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 1.5)
                    .background(diffBackground(for: token.kind))
            }
        }
        .padding(.vertical, 8)
    }

    private var highlightedCode: AttributedString {
        let tokens = SyntaxHighlighter.highlight(code, language: language)
        var result = AttributedString()
        for token in tokens {
            var segment = AttributedString(token.text)
            if token.kind != .plain {
                segment.foregroundColor = color(for: token.kind)
            }
            result.append(segment)
        }
        return result
    }

    private func color(for kind: SyntaxTokenKind) -> Color {
        let isDark = colorScheme == .dark
        switch kind {
        case .plain:
            return palette.text
        case .keyword:
            return isDark ? Color(red: 0.80, green: 0.56, blue: 0.96) : Color(red: 0.61, green: 0.14, blue: 0.58)
        case .string:
            return isDark ? Color(red: 0.99, green: 0.52, blue: 0.44) : Color(red: 0.77, green: 0.10, blue: 0.09)
        case .comment:
            return isDark ? Color(red: 0.49, green: 0.55, blue: 0.60) : Color(red: 0.42, green: 0.47, blue: 0.51)
        case .number:
            return isDark ? Color(red: 0.82, green: 0.75, blue: 0.42) : Color(red: 0.11, green: 0.00, blue: 0.81)
        case .type:
            return isDark ? Color(red: 0.44, green: 0.78, blue: 0.90) : Color(red: 0.11, green: 0.42, blue: 0.50)
        case .property:
            return isDark ? Color(red: 0.52, green: 0.73, blue: 0.99) : Color(red: 0.02, green: 0.31, blue: 0.68)
        case .diffAdded:
            return isDark ? Color(red: 0.52, green: 0.89, blue: 0.58) : Color(red: 0.07, green: 0.39, blue: 0.16)
        case .diffRemoved:
            return isDark ? Color(red: 0.99, green: 0.58, blue: 0.56) : Color(red: 0.64, green: 0.10, blue: 0.12)
        case .diffHunk:
            return palette.accent
        case .diffMeta:
            return palette.secondaryText
        }
    }

    private func diffBackground(for kind: SyntaxTokenKind) -> Color {
        switch kind {
        case .diffAdded:
            return Color.green.opacity(colorScheme == .dark ? 0.16 : 0.12)
        case .diffRemoved:
            return Color.red.opacity(colorScheme == .dark ? 0.16 : 0.12)
        case .diffHunk:
            return palette.accent.opacity(0.08)
        default:
            return Color.clear
        }
    }
}

private struct TableBlockView: View {
    let headers: [AttributedString]
    let alignments: [ColumnAlignment]
    let rows: [[AttributedString]]
    let palette: ThemePalette
    let fontDesign: Font.Design
    let fontScale: Double

    @State private var isHovering = false
    @State private var copied = false
    @State private var cachedHighlight: AttributedString?

    private var columnCount: Int {
        max(headers.count, rows.map(\.count).max() ?? 0)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(.horizontal, showsIndicators: true) {
                Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
                    GridRow {
                        ForEach(0..<columnCount, id: \.self) { col in
                            let cell = col < headers.count ? headers[col] : AttributedString()
                            Text(cell)
                                .font(.system(size: 13.5 * fontScale, weight: .semibold, design: fontDesign))
                                .multilineTextAlignment(textAlignment(for: col))
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(minWidth: 90, maxWidth: .infinity, alignment: frameAlignment(for: col))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .overlay(alignment: .trailing) {
                                    if col < columnCount - 1 {
                                        Rectangle().fill(palette.border.opacity(0.65)).frame(width: 1)
                                    }
                                }
                        }
                    }
                    .background(palette.codeBackground)

                    Rectangle()
                        .fill(palette.border)
                        .frame(height: 1)
                        .gridCellUnsizedAxes(.horizontal)

                    ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                        GridRow {
                            ForEach(0..<columnCount, id: \.self) { col in
                                let cell = col < row.count ? row[col] : AttributedString()
                                Text(cell)
                                    .font(.system(size: 13.5 * fontScale, design: fontDesign))
                                    .lineSpacing(3 * fontScale)
                                    .multilineTextAlignment(textAlignment(for: col))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(minWidth: 90, maxWidth: .infinity, alignment: frameAlignment(for: col))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .overlay(alignment: .trailing) {
                                        if col < columnCount - 1 {
                                            Rectangle().fill(palette.border.opacity(0.45)).frame(width: 1)
                                        }
                                    }
                            }
                        }
                        .background(rowIndex.isMultiple(of: 2) ? Color.clear : palette.codeBackground.opacity(0.42))

                        if rowIndex < rows.count - 1 {
                            Rectangle()
                                .fill(palette.border.opacity(0.55))
                                .frame(height: 1)
                                .gridCellUnsizedAxes(.horizontal)
                        }
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(palette.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if isHovering || copied {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(markdownRepresentation(), forType: .string)
                    copied = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.2))
                        copied = false
                    }
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(copied ? palette.accent : palette.secondaryText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .help("Copy table as Markdown")
                .padding(6)
            }
        }
        .onHover { isHovering = $0 }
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

private struct MarkdownImageView: View {
    let source: String
    let alt: String
    let baseDirectory: URL?
    let palette: ThemePalette

    var body: some View {
        Group {
            if let remoteURL = URL(string: source),
               let scheme = remoteURL.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                AsyncImage(url: remoteURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    case .failure:
                        imageFallback
                    default:
                        ProgressView()
                            .frame(height: 80)
                    }
                }
            } else if let localURL = resolveLocalURL(),
                      let nsImage = NSImage(contentsOf: localURL) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                imageFallback
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var imageFallback: some View {
        Label(alt.isEmpty ? source : alt, systemImage: "photo")
            .font(.system(size: 13))
            .foregroundStyle(palette.secondaryText)
            .padding(10)
            .background(palette.codeBackground, in: RoundedRectangle(cornerRadius: 6))
    }

    private func resolveLocalURL() -> URL? {
        if source.hasPrefix("/") {
            return URL(fileURLWithPath: source)
        }
        return baseDirectory?.appendingPathComponent(source)
    }
}
