import Foundation

public enum LinkTarget: Sendable, Equatable {
    case external(URL)
    case anchor(String)
    case markdownFile(URL, anchor: String?)
    case directory(URL)
    case otherFile(URL)
    case unsupported
}

public enum LinkResolver {
    public static func resolve(_ url: URL, documentURL: URL, vaultFiles: [URL] = []) -> LinkTarget {
        if let scheme = url.scheme?.lowercased() {
            switch scheme {
            case "http", "https", "mailto":
                return .external(url)
            case WikiLinkParser.scheme:
                return resolveWikiLink(url, documentURL: documentURL, vaultFiles: vaultFiles)
            case "file":
                guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
                    return .unsupported
                }
                if let host = components.host, !host.isEmpty, host.lowercased() != "localhost" {
                    return .unsupported
                }
                return classify(path: components.path, baseDir: nil, fragment: components.fragment)
            default:
                return .unsupported
            }
        }

        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
              components.host == nil else {
            return .unsupported
        }

        if components.path.isEmpty {
            guard let fragment = components.fragment, !fragment.isEmpty else {
                return .unsupported
            }
            return .anchor(fragment)
        }

        let baseDir = documentURL.standardizedFileURL.deletingLastPathComponent()
        return classify(path: components.path, baseDir: baseDir, fragment: components.fragment)
    }

    public static func headingID(forAnchor anchor: String, in outline: [OutlineHeading]) -> String? {
        let target = normalizeAnchor(anchor)
        guard !target.isEmpty else { return nil }
        if let match = outline.first(where: { normalizeAnchor($0.id) == target }) {
            return match.id
        }
        return outline.first(where: { normalizeAnchor($0.title) == target })?.id
    }

    private static func resolveWikiLink(
        _ url: URL,
        documentURL: URL,
        vaultFiles: [URL]
    ) -> LinkTarget {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return .unsupported
        }
        let target = components.queryItems?.first { $0.name == "t" }?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rawAnchor = components.queryItems?.first { $0.name == "a" }?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let anchor = (rawAnchor?.isEmpty == false) ? rawAnchor : nil

        if target.isEmpty {
            return anchor.map(LinkTarget.anchor) ?? .unsupported
        }
        guard let resolved = WikiLinkResolver.resolve(
            target: target,
            documentURL: documentURL,
            vaultFiles: vaultFiles
        ) else {
            return .unsupported
        }
        let fileURL = URL(fileURLWithPath: resolved.standardizedFileURL.path, isDirectory: false)
        if FolderScanner.isMarkdownFile(fileURL) {
            return .markdownFile(fileURL, anchor: anchor)
        }
        return .otherFile(fileURL)
    }

    private static func classify(path: String, baseDir: URL?, fragment: String?) -> LinkTarget {
        guard !path.isEmpty else { return .unsupported }
        let isDirPath = path.hasSuffix("/") || path == "." || path == ".."
            || path.hasSuffix("/.") || path.hasSuffix("/..")
        let resolved: URL
        if let baseDir, !path.hasPrefix("/") {
            resolved = URL(fileURLWithPath: path, isDirectory: isDirPath, relativeTo: baseDir).standardizedFileURL
        } else {
            resolved = URL(fileURLWithPath: path, isDirectory: isDirPath).standardizedFileURL
        }
        if isDirPath {
            return .directory(URL(fileURLWithPath: resolved.path, isDirectory: true))
        }
        let fileURL = URL(fileURLWithPath: resolved.path, isDirectory: false)
        if FolderScanner.isMarkdownFile(fileURL) {
            let anchor = (fragment?.isEmpty == false) ? fragment : nil
            return .markdownFile(fileURL, anchor: anchor)
        }
        return .otherFile(fileURL)
    }

    private static func normalizeAnchor(_ value: String) -> String {
        String(
            value
                .precomposedStringWithCanonicalMapping
                .lowercased()
                .unicodeScalars
                .filter(CharacterSet.alphanumerics.contains)
        )
    }
}
