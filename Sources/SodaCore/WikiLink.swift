import Foundation

public struct WikiLink: Sendable, Equatable {
    public static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "svg", "heic"
    ]

    public let target: String
    public let anchor: String?
    public let alias: String?
    public let isEmbed: Bool

    public init(
        target: String,
        anchor: String? = nil,
        alias: String? = nil,
        isEmbed: Bool = false
    ) {
        self.target = target
        self.anchor = anchor
        self.alias = alias
        self.isEmbed = isEmbed
    }

    public var displayText: String {
        alias ?? (target.isEmpty ? "#\(anchor ?? "")" : target)
    }

    public var isImageEmbed: Bool {
        guard isEmbed, !target.isEmpty else { return false }
        let ext = URL(fileURLWithPath: target).pathExtension.lowercased()
        return Self.imageExtensions.contains(ext)
    }
}

public enum WikiLinkParser {
    public enum Token: Sendable, Equatable {
        case text(String)
        case link(WikiLink)
    }

    public static let scheme = "soda-wiki"

    public static func parseTokens(in text: String) -> [Token] {
        guard text.contains("[[") else {
            return text.isEmpty ? [] : [.text(text)]
        }

        var tokens: [Token] = []
        var buffer = ""
        var index = text.startIndex

        func flushBuffer() {
            if !buffer.isEmpty {
                tokens.append(.text(buffer))
                buffer.removeAll(keepingCapacity: true)
            }
        }

        while index < text.endIndex {
            let isEmbed = text[index] == "!"
            let openStart = isEmbed ? text.index(after: index) : index

            if text[openStart...].hasPrefix("[["),
               let contentStart = text.index(openStart, offsetBy: 2, limitedBy: text.endIndex),
               let closeRange = findClosingBrackets(in: text, from: contentStart),
               let parsed = parseInner(text[contentStart..<closeRange.lowerBound], isEmbed: isEmbed) {
                flushBuffer()
                tokens.append(.link(parsed))
                index = closeRange.upperBound
            } else {
                buffer.append(text[index])
                index = text.index(after: index)
            }
        }

        flushBuffer()
        return tokens
    }

    public static func url(for link: WikiLink) -> URL? {
        guard !link.target.isEmpty || (link.anchor?.isEmpty == false) else { return nil }
        var components = URLComponents()
        components.scheme = scheme
        components.host = "open"
        var items = [URLQueryItem(name: "t", value: link.target)]
        if let anchor = link.anchor, !anchor.isEmpty {
            items.append(URLQueryItem(name: "a", value: anchor))
        }
        components.queryItems = items
        return components.url
    }

    private static func findClosingBrackets(in text: String, from start: String.Index) -> Range<String.Index>? {
        var cursor = start
        while cursor < text.endIndex {
            let ch = text[cursor]
            if ch == "\n" || ch == "[" {
                return nil
            }
            if ch == "]" {
                let next = text.index(after: cursor)
                if next < text.endIndex, text[next] == "]" {
                    return cursor..<text.index(after: next)
                }
            }
            cursor = text.index(after: cursor)
        }
        return nil
    }

    private static func parseInner(_ inner: Substring, isEmbed: Bool) -> WikiLink? {
        let trimmed = inner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let targetPart: Substring
        let alias: String?
        if let pipe = trimmed.firstIndex(of: "|") {
            targetPart = trimmed[..<pipe]
            let rawAlias = trimmed[trimmed.index(after: pipe)...].trimmingCharacters(in: .whitespaces)
            alias = rawAlias.isEmpty ? nil : rawAlias
        } else {
            targetPart = trimmed[...]
            alias = nil
        }

        let target: String
        let anchor: String?
        if let hash = targetPart.firstIndex(of: "#") {
            target = targetPart[..<hash].trimmingCharacters(in: .whitespaces)
            let rawAnchor = targetPart[targetPart.index(after: hash)...].trimmingCharacters(in: .whitespaces)
            anchor = rawAnchor.isEmpty ? nil : rawAnchor
        } else {
            target = targetPart.trimmingCharacters(in: .whitespaces)
            anchor = nil
        }

        guard !target.isEmpty || anchor != nil else { return nil }
        return WikiLink(target: target, anchor: anchor, alias: alias, isEmbed: isEmbed)
    }
}

public enum WikiLinkResolver {
    public static func resolve(target: String, documentURL: URL, vaultFiles: [URL]) -> URL? {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = trimmed.replacingOccurrences(of: "\\", with: "/")
        let targetLower = normalized.lowercased()
        let hasSlash = normalized.contains("/")
        let hasExtension = !URL(fileURLWithPath: normalized).pathExtension.isEmpty

        let matches = vaultFiles
            .map(\.standardizedFileURL)
            .filter { file in
                let nameLower = file.lastPathComponent.lowercased()
                let isMD = FolderScanner.isMarkdownFile(file)
                if hasSlash {
                    let pathLower = file.path.lowercased()
                    if pathLower.hasSuffix("/" + targetLower) { return true }
                    if !hasExtension, isMD {
                        return file.deletingPathExtension().path.lowercased().hasSuffix("/" + targetLower)
                    }
                    return false
                } else {
                    if nameLower == targetLower { return true }
                    if !hasExtension, isMD {
                        return file.deletingPathExtension().lastPathComponent.lowercased() == targetLower
                    }
                    return false
                }
            }

        if let best = matches.min(by: { ($0.path.count, $0.path.lowercased()) < ($1.path.count, $1.path.lowercased()) }) {
            return best
        }

        let baseDir = documentURL.standardizedFileURL.deletingLastPathComponent()
        let filename = hasExtension ? normalized : normalized + ".md"
        return URL(fileURLWithPath: filename, relativeTo: baseDir).standardizedFileURL
    }
}
