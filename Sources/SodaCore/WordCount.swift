import Foundation

public enum WordCount {
    public static func count(_ text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        var total = 0
        text.enumerateSubstrings(
            in: text.startIndex..<text.endIndex,
            options: [.byWords, .substringNotRequired]
        ) { _, _, _, _ in
            total += 1
        }
        return total
    }
}
