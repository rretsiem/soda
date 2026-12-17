import Foundation

public enum OpenTarget {
    public static func canonical(_ url: URL) -> URL {
        // Foundation's resolvingSymlinksInPath strips /private on macOS (/tmp, /var); POSIX realpath gives one canonical path.
        guard url.isFileURL else {
            return url.standardizedFileURL.resolvingSymlinksInPath()
        }
        let standardized = url.standardizedFileURL
        if let resolved = resolveRealpath(standardized) {
            return resolved
        }
        // For not-yet-existing files, resolve the nearest existing ancestor so pre- and post-creation paths match.
        var probe = standardized
        var trailing: [String] = []
        while probe.path != "/" {
            trailing.append(probe.lastPathComponent)
            probe.deleteLastPathComponent()
            if var resolved = resolveRealpath(probe) {
                for component in trailing.reversed() {
                    resolved.appendPathComponent(component)
                }
                return resolved
            }
        }
        return standardized.resolvingSymlinksInPath()
    }

    private static func resolveRealpath(_ url: URL) -> URL? {
        guard let resolved = url.withUnsafeFileSystemRepresentation({ ptr in
            ptr.flatMap { realpath($0, nil) }
        }) else { return nil }
        defer { free(resolved) }
        return URL(fileURLWithPath: String(cString: resolved))
    }
}
