import Foundation

public struct OKFEvent: Sendable, Equatable {
    public let actor: String?
    public let timestamp: Date?

    public init(actor: String? = nil, timestamp: Date? = nil) {
        self.actor = actor
        self.timestamp = timestamp
    }
}

public enum OKFTrustStatus: Sendable, Equatable {
    case verified
    case staleVerification
    case generated
    case unknown
}

public struct OKFMetadata: Sendable, Equatable {
    public struct ExtensionField: Sendable, Equatable {
        public let key: String
        public let value: String

        public init(key: String, value: String) {
            self.key = key
            self.value = value
        }
    }

    public static let recognizedTypes: Set<String> = [
        "concept", "howto", "reference", "decision", "metric"
    ]

    public let type: String?
    public let status: String?
    public let title: String?
    public let version: String?
    public let license: String?
    public let description: String?
    public let staleAfter: Date?
    public let supersededBy: String?
    public let generated: OKFEvent?
    public let verified: OKFEvent?
    public let entries: [String]
    public let extensions: [ExtensionField]

    public init(
        type: String? = nil,
        status: String? = nil,
        title: String? = nil,
        version: String? = nil,
        license: String? = nil,
        description: String? = nil,
        staleAfter: Date? = nil,
        supersededBy: String? = nil,
        generated: OKFEvent? = nil,
        verified: OKFEvent? = nil,
        entries: [String] = [],
        extensions: [ExtensionField] = []
    ) {
        self.type = type
        self.status = status
        self.title = title
        self.version = version
        self.license = license
        self.description = description
        self.staleAfter = staleAfter
        self.supersededBy = supersededBy
        self.generated = generated
        self.verified = verified
        self.entries = entries
        self.extensions = extensions
    }

    public var isRecognizedType: Bool {
        type.map { Self.recognizedTypes.contains($0.lowercased()) } ?? false
    }

    public var isBundle: Bool {
        !entries.isEmpty || version != nil || license != nil
    }

    /// OKF v0.3 trust rule: verified only when `verified.timestamp` exists and is at or after
    /// `generated.timestamp` (when present).
    public var trustStatus: OKFTrustStatus {
        if let verifiedAt = verified?.timestamp {
            if let generatedAt = generated?.timestamp, verifiedAt < generatedAt {
                return .staleVerification
            }
            return .verified
        }
        return generated != nil ? .generated : .unknown
    }

    public func isStale(relativeTo now: Date = .now) -> Bool {
        staleAfter.map { now > $0 } ?? false
    }

    public static func parse(from frontmatter: Frontmatter) -> OKFMetadata? {
        func scalar(_ name: String) -> String? {
            guard let raw = frontmatter.fields.first(where: { $0.key.lowercased() == name })?.value else {
                return nil
            }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        let type = scalar("type")
        let status = scalar("status")
        let title = scalar("title")
        let version = scalar("version")
        let license = scalar("license")
        let description = scalar("description")
        let staleAfter = scalar("stale_after").flatMap(parseDate)
        let supersededBy = scalar("superseded_by")

        let nested = parseNestedMaps(from: frontmatter.raw)
        let generated = makeEvent(from: nested["generated"], actorKey: "agent")
        let verified = makeEvent(from: nested["verified"], actorKey: "author")
        let entries = scalar("entries").map(parseList) ?? []
        let extensions = frontmatter.fields
            .filter { $0.key.lowercased().hasPrefix("x-") }
            .map { ExtensionField(key: $0.key, value: $0.value) }

        let hasOKFSignal = type != nil
            || status != nil
            || version != nil
            || license != nil
            || staleAfter != nil
            || supersededBy != nil
            || generated != nil
            || verified != nil
            || !entries.isEmpty
            || !extensions.isEmpty

        guard hasOKFSignal else { return nil }

        return OKFMetadata(
            type: type,
            status: status,
            title: title,
            version: version,
            license: license,
            description: description,
            staleAfter: staleAfter,
            supersededBy: supersededBy,
            generated: generated,
            verified: verified,
            entries: entries,
            extensions: extensions
        )
    }

    // shortcut: 2-level YAML map and flat list parser only; replace if nested OKF objects deepen.
    private static func parseNestedMaps(from raw: String) -> [String: [String: String]] {
        var result: [String: [String: String]] = [:]
        var currentParent: String?

        for rawLine in raw.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.hasSuffix("\r") ? rawLine.dropLast() : rawLine
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }

            let isIndented = line.first == " " || line.first == "\t"
            guard let (key, value) = splitKeyValue(trimmed) else {
                if !isIndented { currentParent = nil }
                continue
            }

            if !isIndented {
                currentParent = value.isEmpty ? key.lowercased() : nil
            } else if let parent = currentParent, !value.isEmpty {
                result[parent, default: [:]][key.lowercased()] = stripMatchingQuotes(value)
            }
        }
        return result
    }

    private static func splitKeyValue(_ line: String) -> (String, String)? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let after = line[line.index(after: colon)...]
        guard after.isEmpty || after.first == " " || after.first == "\t" else { return nil }
        let key = line[..<colon].trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return nil }
        return (key, after.trimmingCharacters(in: .whitespaces))
    }

    private static func makeEvent(from map: [String: String]?, actorKey: String) -> OKFEvent? {
        guard let map else { return nil }
        let actor = map[actorKey].flatMap { $0.isEmpty ? nil : $0 }
        let timestamp = map["timestamp"].flatMap(parseDate)
        guard actor != nil || timestamp != nil else { return nil }
        return OKFEvent(actor: actor, timestamp: timestamp)
    }

    private static func parseList(_ value: String) -> [String] {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("["), trimmed.hasSuffix("]") {
            return trimmed.dropFirst().dropLast()
                .split(separator: ",")
                .map { stripMatchingQuotes($0.trimmingCharacters(in: .whitespaces)) }
                .filter { !$0.isEmpty }
        }
        var items: [String] = []
        for rawLine in trimmed.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("- ") else { continue }
            let item = stripMatchingQuotes(line.dropFirst(2).trimmingCharacters(in: .whitespaces))
            if !item.isEmpty { items.append(item) }
        }
        return items
    }

    private static let isoFractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let isoStandard = Date.ISO8601FormatStyle(includingFractionalSeconds: false)
    private static let isoDateOnly = Date.ISO8601FormatStyle.iso8601.year().month().day()

    private static func parseDate(_ value: String) -> Date? {
        let trimmed = stripMatchingQuotes(value.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !trimmed.isEmpty else { return nil }

        if let date = try? isoFractional.parse(trimmed) { return date }
        if let date = try? isoStandard.parse(trimmed) { return date }
        return try? isoDateOnly.parse(trimmed)
    }

    private static func stripMatchingQuotes(_ value: String) -> String {
        guard value.count >= 2, let first = value.first, let last = value.last,
              (first == "\"" && last == "\"") || (first == "'" && last == "'") else {
            return value
        }
        return String(value.dropFirst().dropLast())
    }
}
