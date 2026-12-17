import Foundation

public struct Frontmatter: Sendable, Equatable {
    public struct Field: Sendable, Equatable {
        public let key: String
        public let value: String

        public init(key: String, value: String) {
            self.key = key
            self.value = value
        }
    }

    public let fields: [Field]
    public let raw: String

    public init(fields: [Field] = [], raw: String) {
        self.fields = fields
        self.raw = raw
    }

    /// Splits leading YAML frontmatter from `source`.
    /// Every frontmatter line is replaced with an empty line in `body` so 1-based line numbers
    /// (such as `TaskCheckbox.sourceLine`) remain aligned with the original file.
    public static func split(_ source: String) -> (frontmatter: Frontmatter?, body: String) {
        let scalars = source.unicodeScalars
        guard !scalars.isEmpty else { return (nil, source) }

        var cursor = scalars.startIndex
        if scalars[cursor] == "\u{FEFF}" {
            cursor = scalars.index(after: cursor)
        }

        let firstLine = readLine(in: scalars, from: cursor)
        guard isFence(firstLine.content, delimiter: "---"),
              let innerStart = firstLine.nextStart else {
            return (nil, source)
        }

        var emptyPrefix = firstLine.ending
        var innerLines: [String] = []
        var lineStart = innerStart

        while lineStart <= scalars.endIndex {
            let line = readLine(in: scalars, from: lineStart)
            if isFence(line.content, delimiter: "---") || isFence(line.content, delimiter: "...") {
                let fields = parseFields(innerLines)
                guard !fields.isEmpty else { return (nil, source) }
                let raw = String(scalars[innerStart..<lineStart])
                var body = emptyPrefix
                body.append(line.ending)
                if let nextStart = line.nextStart {
                    body.reserveCapacity(body.utf8.count + source.utf8.distance(from: nextStart, to: source.utf8.endIndex))
                    body.append(contentsOf: source[nextStart..<source.endIndex])
                }
                return (Frontmatter(fields: fields, raw: raw), body)
            }
            innerLines.append(line.content)
            emptyPrefix += line.ending
            guard let next = line.nextStart else {
                return (nil, source)
            }
            lineStart = next
        }

        return (nil, source)
    }

    private static func readLine(
        in scalars: String.UnicodeScalarView,
        from start: String.Index
    ) -> (content: String, ending: String, nextStart: String.Index?) {
        if let newline = scalars[start...].firstIndex(of: "\n") {
            let hasCR = newline > start && scalars[scalars.index(before: newline)] == "\r"
            let contentEnd = hasCR ? scalars.index(before: newline) : newline
            let ending = hasCR ? "\r\n" : "\n"
            return (String(scalars[start..<contentEnd]), ending, scalars.index(after: newline))
        }
        return (String(scalars[start..<scalars.endIndex]), "", nil)
    }

    private static func isFence(_ line: String, delimiter: String) -> Bool {
        line.hasPrefix(delimiter) && line.dropFirst(delimiter.count).allSatisfy { $0 == " " }
    }

    // shortcut: flat key/value parser only (no nested maps or escapes); replace when #23 adds OKF.
    private static func parseFields(_ lines: [String]) -> [Field] {
        var entries: [(key: String, value: String)] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            let isContinuation = line.first == " " || line.first == "\t" || line.hasPrefix("- ") || line == "-"
            if isContinuation {
                guard !entries.isEmpty else { continue }
                if entries[entries.count - 1].value.isEmpty {
                    entries[entries.count - 1].value = trimmed
                } else {
                    entries[entries.count - 1].value += "\n" + trimmed
                }
                continue
            }

            guard !trimmed.hasPrefix("#"), let colon = line.firstIndex(of: ":") else { continue }
            let afterColon = line[line.index(after: colon)...]
            guard afterColon.isEmpty || afterColon.first == " " || afterColon.first == "\t" else { continue }

            let key = line[..<colon].trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty else { continue }
            let value = stripMatchingQuotes(afterColon.trimmingCharacters(in: .whitespaces))
            entries.append((key: key, value: value))
        }
        return entries.map { Field(key: $0.key, value: $0.value) }
    }

    private static func stripMatchingQuotes(_ value: String) -> String {
        guard value.count >= 2, let first = value.first, let last = value.last,
              (first == "\"" && last == "\"") || (first == "'" && last == "'") else {
            return value
        }
        return String(value.dropFirst().dropLast())
    }
}
