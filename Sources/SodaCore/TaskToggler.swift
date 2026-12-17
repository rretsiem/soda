import Foundation

public enum TaskToggler {
    /// Toggles the Markdown task checkbox on a 1-based line number (`[ ]` <-> `[x]`).
    /// Returns `nil` if the line is out of bounds or does not contain a task list item.
    public static func toggleCheckbox(in source: String, atLine lineNumber: Int) -> String? {
        guard lineNumber >= 1 else { return nil }

        // Preserve exact line endings (\n vs \r\n) by slicing on unicodeScalars (since \r\n is one Character).
        let scalars = source.unicodeScalars
        var currentLine = 1
        var lineStart = scalars.startIndex

        while lineStart < scalars.endIndex {
            let lineEnd = scalars[lineStart...].firstIndex(of: "\n") ?? scalars.endIndex
            if currentLine == lineNumber {
                let line = String(scalars[lineStart..<lineEnd])
                guard let toggled = toggleCheckboxInLine(line) else { return nil }
                var updated = source
                updated.replaceSubrange(lineStart..<lineEnd, with: toggled)
                return updated
            }
            if lineEnd == scalars.endIndex {
                break
            }
            lineStart = scalars.index(after: lineEnd)
            currentLine += 1
        }
        return nil
    }

    // Matches optional indentation/blockquote prefixes, list marker (-, *, +, or 1.), spaces, then [ ] / [x] / [X].
    private static let checkboxRegex = try? NSRegularExpression(
        pattern: #"^((?:\s|>\s*)*(?:[-*+]|\d+[.)])\s+)\[([ xX])\]"#
    )

    private static func toggleCheckboxInLine(_ line: String) -> String? {
        guard let regex = checkboxRegex else { return nil }
        let range = NSRange(location: 0, length: line.utf16.count)
        guard let match = regex.firstMatch(in: line, range: range), match.numberOfRanges == 3,
              let stateRange = Range(match.range(at: 2), in: line) else {
            return nil
        }

        let replacement = (line[stateRange] == " ") ? "x" : " "
        var updated = line
        updated.replaceSubrange(stateRange, with: replacement)
        return updated
    }
}
