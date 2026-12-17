import Foundation

public enum OpenTarget {
    public static func canonical(_ url: URL) -> URL {
        url.standardizedFileURL
    }
}
