import Foundation

public struct FolderEntry: Identifiable, Hashable, Sendable {
    public let id: URL
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public let children: [FolderEntry]?

    public init(url: URL, isDirectory: Bool, children: [FolderEntry]? = nil) {
        let standardized = url.standardizedFileURL
        self.id = standardized
        self.url = standardized
        self.name = standardized.lastPathComponent
        self.isDirectory = isDirectory
        self.children = children
    }
}

public enum FolderScanner {
    public static let markdownExtensions: Set<String> = ["md", "markdown", "mkd", "mdown"]
    private static let ignoredDirectories: Set<String> = [
        ".git", "node_modules", ".build", "DerivedData", ".swiftpm", "dist", "build"
    ]

    public static func isMarkdownFile(_ url: URL) -> Bool {
        markdownExtensions.contains(url.pathExtension.lowercased())
    }

    /// Scans a directory for Markdown files (up to `maxDepth` levels deep), pruning empty folders.
    public static func scan(directory: URL, maxDepth: Int = 4) -> [FolderEntry] {
        scanRecursive(directory: directory.standardizedFileURL, depth: 0, maxDepth: maxDepth)
    }

    private static func scanRecursive(directory: URL, depth: Int, maxDepth: Int) -> [FolderEntry] {
        guard depth <= maxDepth, !Task.isCancelled else { return [] }
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]
        let keySet = Set(keys)
        guard let urls = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var folders: [FolderEntry] = []
        var files: [FolderEntry] = []

        for url in urls {
            guard !Task.isCancelled else { return [] }
            let values = try? url.resourceValues(forKeys: keySet)
            if values?.isSymbolicLink == true || values?.isPackage == true { continue }
            let isDir = values?.isDirectory ?? false
            if isDir {
                guard !ignoredDirectories.contains(url.lastPathComponent), depth < maxDepth else { continue }
                let nested = scanRecursive(directory: url, depth: depth + 1, maxDepth: maxDepth)
                if !nested.isEmpty {
                    folders.append(FolderEntry(url: url, isDirectory: true, children: nested))
                }
            } else if isMarkdownFile(url) {
                files.append(FolderEntry(url: url, isDirectory: false))
            }
        }

        folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        files.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return folders + files
    }
}
