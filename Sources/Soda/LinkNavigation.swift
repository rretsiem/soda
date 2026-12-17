import AppKit
import Foundation
import SodaCore
import SwiftUI

extension WindowModel {
    func openLink(_ url: URL) -> OpenURLAction.Result {
        guard let documentURL = session.currentFile else {
            if let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) {
                return .systemAction
            }
            return .discarded
        }

        var vaultFiles = Self.flattenFiles(session.folderEntries)
        if url.scheme == WikiLinkParser.scheme, vaultFiles.isEmpty, let root = session.rootFolder {
            let entries = FolderScanner.scan(directory: root)
            session.folderEntries = entries
            vaultFiles = Self.flattenFiles(entries)
        }
        switch LinkResolver.resolve(url, documentURL: documentURL, vaultFiles: vaultFiles) {
        case .external:
            return .systemAction

        case .anchor(let anchor):
            if let targetID = LinkResolver.headingID(forAnchor: anchor, in: session.parsed.outline) {
                scrollTarget = targetID
            }
            return .handled

        case .directory(let dirURL):
            guard existingFileIsDirectory(dirURL) != nil else { return .handled }
            pendingAnchor = nil
            open(dirURL)
            return .handled

        case .markdownFile(let fileURL, let anchor):
            guard let isDir = existingFileIsDirectory(fileURL) else { return .handled }
            if isDir {
                pendingAnchor = nil
                open(fileURL)
                return .handled
            }
            let canonicalFile = OpenTarget.canonical(fileURL)
            if canonicalFile == session.currentFile {
                pendingAnchor = nil
                if let anchor,
                   let targetID = LinkResolver.headingID(forAnchor: anchor, in: session.parsed.outline) {
                    scrollTarget = targetID
                }
                return .handled
            }
            if isInsideRootFolder(canonicalFile) {
                session.selectSidebarFile(canonicalFile)
            } else {
                open(canonicalFile)
            }
            pendingAnchor = anchor
            return .handled

        case .otherFile(let fileURL):
            guard let isDir = existingFileIsDirectory(fileURL) else { return .handled }
            if isDir {
                open(fileURL)
                return .handled
            }
            // Reveal untrusted non-Markdown files in Finder; never open or execute them.
            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
            return .handled

        case .unsupported:
            session.loadError = "Unsupported link: \(url.absoluteString)"
            return .handled
        }
    }

    private func existingFileIsDirectory(_ url: URL) -> Bool? {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            session.loadError = "Link target not found: \(url.path)"
            return nil
        }
        return isDir.boolValue
    }

    private func isInsideRootFolder(_ fileURL: URL) -> Bool {
        guard let root = session.rootFolder else { return false }
        let rootPath = OpenTarget.canonical(root).path
        let filePath = OpenTarget.canonical(fileURL).path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        return filePath.hasPrefix(prefix)
    }

    private static func flattenFiles(_ entries: [FolderEntry]) -> [URL] {
        entries.flatMap { entry in
            entry.isDirectory ? flattenFiles(entry.children ?? []) : [entry.url]
        }
    }
}
