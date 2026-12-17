import Foundation

public enum OpenTarget {
    public static func canonical(_ url: URL) -> URL {
        // Foundation's resolvingSymlinksInPath strips /private on macOS (/tmp, /var); POSIX realpath gives one canonical path.
        if url.isFileURL, let resolved = url.withUnsafeFileSystemRepresentation({ ptr in
            ptr.flatMap { realpath($0, nil) }
        }) {
            defer { free(resolved) }
            return URL(fileURLWithPath: String(cString: resolved))
        }
        return url.standardizedFileURL.resolvingSymlinksInPath()
    }
}
