import Foundation

public enum SyntaxTokenKind: Sendable, Equatable {
    case plain
    case keyword
    case string
    case comment
    case number
    case type
    case property
    case diffAdded
    case diffRemoved
    case diffHunk
    case diffMeta
}

public struct SyntaxToken: Sendable, Equatable {
    public let text: String
    public let kind: SyntaxTokenKind

    public init(text: String, kind: SyntaxTokenKind) {
        self.text = text
        self.kind = kind
    }
}

public enum SyntaxHighlighter {
    private final class CachedTokens: NSObject, @unchecked Sendable {
        let code: String
        let tokens: [SyntaxToken]
        init(code: String, tokens: [SyntaxToken]) {
            self.code = code
            self.tokens = tokens
        }
    }

    // NSCache is documented thread-safe for concurrent get/set across tasks.
    private nonisolated(unsafe) static let tokenCache: NSCache<NSString, CachedTokens> = {
        let cache = NSCache<NSString, CachedTokens>()
        cache.countLimit = 128
        return cache
    }()

    /// Highlights a code block into ordered tokens covering the exact input string.
    public static func highlight(_ code: String, language: String?) -> [SyntaxToken] {
        guard !code.isEmpty else { return [] }
        let lang = language?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""

        if lang == "diff" || lang == "patch" {
            return highlightDiff(code)
        }

        guard let spec = LanguageSpec.forLanguage(lang) else {
            return [SyntaxToken(text: code, kind: .plain)]
        }

        let cacheKey = "\(lang):\(code.utf8.count):\(StableHash.fnv1a64Hex(code))" as NSString
        if let cached = tokenCache.object(forKey: cacheKey), cached.code == code {
            return cached.tokens
        }

        let tokens = tokenize(code, spec: spec)
        tokenCache.setObject(CachedTokens(code: code, tokens: tokens), forKey: cacheKey)
        return tokens
    }

    private static func highlightDiff(_ code: String) -> [SyntaxToken] {
        var tokens: [SyntaxToken] = []
        let scalars = code.unicodeScalars
        var start = scalars.startIndex

        while start < scalars.endIndex {
            let lineEnd = scalars[start...].firstIndex(of: "\n")
            let nextStart = lineEnd.map { scalars.index(after: $0) } ?? scalars.endIndex
            let line = String(scalars[start..<nextStart])

            let kind: SyntaxTokenKind
            if line.hasPrefix("+++") || line.hasPrefix("---") || line.hasPrefix("diff ") || line.hasPrefix("index ") {
                kind = .diffMeta
            } else if line.hasPrefix("@@") {
                kind = .diffHunk
            } else if line.hasPrefix("+") {
                kind = .diffAdded
            } else if line.hasPrefix("-") {
                kind = .diffRemoved
            } else {
                kind = .plain
            }
            tokens.append(SyntaxToken(text: line, kind: kind))
            start = nextStart
        }
        return tokens
    }

    private static func tokenize(_ code: String, spec: LanguageSpec) -> [SyntaxToken] {
        let utf16Length = code.utf16.count
        let fullRange = NSRange(location: 0, length: utf16Length)
        let matches = spec.regex.matches(in: code, range: fullRange)
        guard !matches.isEmpty else {
            return [SyntaxToken(text: code, kind: .plain)]
        }

        var tokens: [SyntaxToken] = []
        tokens.reserveCapacity(matches.count * 2 + 1)
        var cursor = 0

        for match in matches {
            let range = match.range
            if range.location > cursor,
               let plainRange = Range(NSRange(location: cursor, length: range.location - cursor), in: code) {
                tokens.append(SyntaxToken(text: String(code[plainRange]), kind: .plain))
            }

            if let tokenRange = Range(range, in: code) {
                let kind = spec.kind(for: match)
                tokens.append(SyntaxToken(text: String(code[tokenRange]), kind: kind))
            }
            cursor = range.location + range.length
        }

        if cursor < utf16Length,
           let tailRange = Range(NSRange(location: cursor, length: utf16Length - cursor), in: code) {
            tokens.append(SyntaxToken(text: String(code[tailRange]), kind: .plain))
        }
        return tokens
    }
}

// NSRegularExpression is immutable and thread-safe once compiled.
private struct LanguageSpec: @unchecked Sendable {
    let regex: NSRegularExpression
    let groupKinds: [SyntaxTokenKind]

    func kind(for match: NSTextCheckingResult) -> SyntaxTokenKind {
        for (index, kind) in groupKinds.enumerated() {
            if match.range(at: index + 1).location != NSNotFound {
                return kind
            }
        }
        return .plain
    }

    static func forLanguage(_ lang: String) -> LanguageSpec? {
        cache[lang]
    }

    private static let cache: [String: LanguageSpec] = {
        var specs: [String: LanguageSpec] = [:]
        func register(_ aliases: [String], _ spec: LanguageSpec?) {
            guard let spec else { return }
            for alias in aliases {
                specs[alias] = spec
            }
        }

        register(["swift"], build(
            comment: #"//[^\n]*|/\*[\s\S]*?\*/"#,
            string: #"\"\"\"[\s\S]*?\"\"\"|\"(?:\\.|[^\"\\\n])*\""#,
            keywords: swiftKeywords,
            type: #"\b[A-Z][A-Za-z0-9_]*\b|@[A-Za-z_][A-Za-z0-9_]*"#,
            number: #"\b0[xXoObB][0-9A-Fa-f_]+\b|\b\d[\d_]*(?:\.\d[\d_]*)?\b"#
        ))
        register(["ts", "typescript", "tsx", "js", "javascript", "jsx", "mjs", "cjs"], build(
            comment: #"//[^\n]*|/\*[\s\S]*?\*/"#,
            string: #"`(?:\\[\s\S]|[^`\\])*`|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'"#,
            keywords: jsKeywords,
            type: #"\b[A-Z][A-Za-z0-9_]*\b"#,
            number: #"\b0[xXoObB][0-9A-Fa-f_]+n?\b|\b\d[\d_]*(?:\.\d[\d_]*)?n?\b"#
        ))
        register(["py", "python"], build(
            comment: #"#[^\n]*"#,
            string: #"\"\"\"[\s\S]*?\"\"\"|'''[\s\S]*?'''|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'"#,
            keywords: pythonKeywords,
            type: #"\b[A-Z][A-Za-z0-9_]*\b|@[A-Za-z_][A-Za-z0-9_.]*"#,
            number: #"\b0[xXoObB][0-9A-Fa-f_]+\b|\b\d[\d_]*(?:\.\d[\d_]*)?\b"#
        ))
        register(["sh", "bash", "zsh", "shell"], build(
            comment: #"#[^\n]*"#,
            property: #"\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"#,
            string: #"\"(?:\\.|[^\"\\])*\"|'[^']*'"#,
            keywords: shellKeywords,
            number: #"\b\d+\b"#
        ))
        register(["json", "jsonc"], build(
            comment: #"//[^\n]*|/\*[\s\S]*?\*/"#,
            property: #"\"(?:\\.|[^\"\\\n])*\"(?=\s*:)"#,
            string: #"\"(?:\\.|[^\"\\\n])*\""#,
            keywords: ["true", "false", "null"],
            number: #"-?\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b"#
        ))
        register(["yaml", "yml", "toml"], build(
            comment: #"#[^\n]*"#,
            property: #"(?m)^[\t ]*(?:-\s+)?[A-Za-z0-9_.-]+(?=\s*[:=])"#,
            string: #"\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'"#,
            keywords: ["true", "false", "null", "yes", "no"],
            number: #"\b\d+(?:\.\d+)?\b"#
        ))
        register(["rs", "rust"], build(
            comment: #"//[^\n]*|/\*[\s\S]*?\*/"#,
            string: #"\"(?:\\.|[^\"\\\n])*\""#,
            keywords: rustKeywords,
            type: #"\b[A-Z][A-Za-z0-9_]*\b|\b(?:u|i)(?:8|16|32|64|128|size)\b|\bf(?:32|64)\b|\bbool\b|\bstr\b"#,
            number: #"\b0[xXoObB][0-9A-Fa-f_]+\b|\b\d[\d_]*(?:\.\d[\d_]*)?\b"#
        ))
        register(["go", "golang"], build(
            comment: #"//[^\n]*|/\*[\s\S]*?\*/"#,
            string: #"`[^`]*`|\"(?:\\.|[^\"\\\n])*\""#,
            keywords: goKeywords,
            type: #"\b[A-Z][A-Za-z0-9_]*\b|\b(?:string|bool|byte|rune|error|any|int|int8|int16|int32|int64|uint|uint8|uint16|uint32|uint64|float32|float64)\b"#,
            number: #"\b0[xXoObB][0-9A-Fa-f_]+\b|\b\d[\d_]*(?:\.\d[\d_]*)?\b"#
        ))
        register(["sql"], build(
            comment: #"--[^\n]*|/\*[\s\S]*?\*/"#,
            string: #"'(?:''|[^'])*'"#,
            keywords: sqlKeywords,
            caseInsensitiveKeywords: true,
            number: #"\b\d+(?:\.\d+)?\b"#
        ))
        register(["c", "cpp", "c++", "cc", "h", "hpp", "objc", "objective-c"], build(
            comment: #"//[^\n]*|/\*[\s\S]*?\*/"#,
            string: #"\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'"#,
            keywords: cKeywords,
            type: #"\b[A-Z][A-Za-z0-9_]*\b|#[a-z]+"#,
            number: #"\b0[xX][0-9A-Fa-f]+\b|\b\d+(?:\.\d+)?[uUlLfF]*\b"#
        ))
        register(["html", "xml", "svg"], build(
            comment: #"<!--[\s\S]*?-->"#,
            property: #"\b[A-Za-z_:][A-Za-z0-9_.:-]*(?=\s*=)"#,
            string: #"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'"#,
            type: #"</?[A-Za-z][A-Za-z0-9:_-]*|/?> "#.trimmingCharacters(in: .whitespaces)
        ))
        register(["css", "scss"], build(
            comment: #"/\*[\s\S]*?\*/|//[^\n]*"#,
            property: #"\b[a-z-]+(?=\s*:)|--[a-zA-Z0-9-]+"#,
            string: #"\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'"#,
            type: #"[.#][A-Za-z_-][A-Za-z0-9_-]*|@[a-z-]+"#,
            number: #"#[0-9A-Fa-f]{3,8}\b|\b\d+(?:\.\d+)?(?:px|rem|em|%|vh|vw|s|ms|deg)?\b"#
        ))

        return specs
    }()

    private static func build(
        comment: String? = nil,
        property: String? = nil,
        string: String? = nil,
        keywords: [String]? = nil,
        caseInsensitiveKeywords: Bool = false,
        type: String? = nil,
        number: String? = nil
    ) -> LanguageSpec? {
        var parts: [String] = []
        var kinds: [SyntaxTokenKind] = []

        func add(_ pattern: String?, _ kind: SyntaxTokenKind) {
            guard let pattern, !pattern.isEmpty else { return }
            parts.append("(\(pattern))")
            kinds.append(kind)
        }

        // Order matters: comments & strings win before keywords/types.
        add(comment, .comment)
        add(property, .property)
        add(string, .string)
        if let keywords, !keywords.isEmpty {
            let escaped = keywords.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
            let prefix = caseInsensitiveKeywords ? "(?i)" : ""
            add("\(prefix)\\b(?:\(escaped))\\b", .keyword)
        }
        add(type, .type)
        add(number, .number)

        guard !parts.isEmpty,
              let regex = try? NSRegularExpression(pattern: parts.joined(separator: "|")) else {
            return nil
        }
        return LanguageSpec(regex: regex, groupKinds: kinds)
    }

    private static let swiftKeywords = [
        "actor", "as", "async", "await", "break", "case", "catch", "class", "continue", "default",
        "defer", "do", "else", "enum", "extension", "false", "fileprivate", "final", "for", "func",
        "guard", "if", "import", "in", "indirect", "init", "inout", "internal", "is", "let", "mutating",
        "nil", "nonisolated", "open", "operator", "override", "private", "protocol", "public", "repeat",
        "rethrows", "return", "self", "Self", "some", "any", "static", "struct", "subscript", "super",
        "switch", "throw", "throws", "true", "try", "typealias", "var", "weak", "where", "while"
    ]

    private static let jsKeywords = [
        "as", "async", "await", "break", "case", "catch", "class", "const", "continue", "debugger",
        "default", "delete", "do", "else", "enum", "export", "extends", "false", "finally", "for",
        "from", "function", "if", "implements", "import", "in", "instanceof", "interface", "let",
        "new", "null", "of", "private", "protected", "public", "readonly", "return", "static", "super",
        "switch", "this", "throw", "true", "try", "type", "typeof", "undefined", "var", "void", "while", "yield"
    ]

    private static let pythonKeywords = [
        "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif",
        "else", "except", "False", "finally", "for", "from", "global", "if", "import", "in", "is",
        "lambda", "match", "None", "nonlocal", "not", "or", "pass", "raise", "return", "True", "try",
        "while", "with", "yield"
    ]

    private static let shellKeywords = [
        "case", "do", "done", "elif", "else", "esac", "export", "fi", "for", "function", "if", "in",
        "local", "readonly", "return", "select", "set", "shift", "then", "until", "while", "true", "false"
    ]

    private static let rustKeywords = [
        "as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum", "extern",
        "false", "fn", "for", "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut", "pub",
        "ref", "return", "self", "Self", "static", "struct", "super", "trait", "true", "type", "unsafe",
        "use", "where", "while"
    ]

    private static let goKeywords = [
        "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "false",
        "for", "func", "go", "goto", "if", "import", "interface", "map", "nil", "package", "range",
        "return", "select", "struct", "switch", "true", "type", "var"
    ]

    private static let sqlKeywords = [
        "select", "from", "where", "insert", "into", "values", "update", "set", "delete", "create",
        "table", "alter", "drop", "index", "view", "join", "left", "right", "inner", "outer", "full",
        "on", "as", "and", "or", "not", "in", "is", "null", "true", "false", "order", "by", "group",
        "having", "limit", "offset", "distinct", "union", "all", "case", "when", "then", "else", "end",
        "primary", "key", "foreign", "references", "unique", "default", "asc", "desc", "with", "returning"
    ]

    private static let cKeywords = [
        "auto", "bool", "break", "case", "catch", "char", "class", "const", "constexpr", "continue",
        "default", "delete", "do", "double", "else", "enum", "extern", "false", "float", "for", "if",
        "inline", "int", "long", "namespace", "new", "nullptr", "NULL", "private", "protected", "public",
        "return", "short", "signed", "sizeof", "static", "struct", "switch", "template", "this", "throw",
        "true", "try", "typedef", "typename", "union", "unsigned", "using", "virtual", "void", "volatile", "while"
    ]
}
