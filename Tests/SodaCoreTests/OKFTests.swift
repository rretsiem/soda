import Foundation
import SodaCore
import Testing

@Suite("OKFMetadata")
struct OKFTests {
    private static func utc(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 0,
        _ minute: Int = 0,
        _ second: Int = 0,
        nanosecond: Int = 0
    ) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            second: second,
            nanosecond: nanosecond
        ))!
    }

    private func parseOKF(_ yaml: String) -> OKFMetadata? {
        let source = "---\n\(yaml)\n---\nBody\n"
        guard let fm = Frontmatter.split(source).frontmatter else { return nil }
        return OKFMetadata.parse(from: fm)
    }

    @Test("Returns nil for plain YAML frontmatter without OKF fields")
    func returnsNilForPlainFrontmatter() {
        let meta = parseOKF("""
        title: Regular Note
        description: Just a description
        author: René
        tags:
          - swift
          - notes
        """)
        #expect(meta == nil)
    }

    @Test("Parses full OKF concept document including nested generated/verified and x-* extensions")
    func parsesFullConceptDocument() throws {
        let meta = try #require(parseOKF("""
        title: "Zero-Copy Buffers"
        type: concept
        status: active
        description: Explains buffer ownership.
        stale_after: 2026-06-01
        superseded_by: ./zero-copy-v2.md
        generated:
          agent: "claude-opus-4"
          timestamp: 2026-01-15T10:00:00Z
        verified:
          author: René
          timestamp: 2026-01-16T08:30:00.500Z
        x-owner: platform-team
        x-tier: "core"
        """))

        #expect(meta.title == "Zero-Copy Buffers")
        #expect(meta.type == "concept")
        #expect(meta.isRecognizedType == true)
        #expect(meta.status == "active")
        #expect(meta.description == "Explains buffer ownership.")
        #expect(meta.staleAfter == Self.utc(2026, 6, 1))
        #expect(meta.supersededBy == "./zero-copy-v2.md")
        #expect(meta.generated == OKFEvent(actor: "claude-opus-4", timestamp: Self.utc(2026, 1, 15, 10, 0, 0)))
        #expect(meta.verified == OKFEvent(
            actor: "René",
            timestamp: Self.utc(2026, 1, 16, 8, 30, 0, nanosecond: 500_000_000)
        ))
        #expect(meta.extensions == [
            OKFMetadata.ExtensionField(key: "x-owner", value: "platform-team"),
            OKFMetadata.ExtensionField(key: "x-tier", value: "core"),
        ])
        #expect(meta.trustStatus == .verified)
        #expect(meta.isBundle == false)
    }

    @Test("Recognizes standard OKF types and preserves unknown types gracefully")
    func recognizesStandardAndUnknownTypes() throws {
        for standard in ["concept", "howto", "reference", "decision", "metric", "CONCEPT"] {
            let meta = try #require(parseOKF("type: \(standard)"))
            #expect(meta.type == standard)
            #expect(meta.isRecognizedType == true)
        }

        let custom = try #require(parseOKF("type: runbook"))
        #expect(custom.type == "runbook")
        #expect(custom.isRecognizedType == false)
    }

    @Test("Trust rule: verified only when verified.timestamp >= generated.timestamp (RFC 3339)")
    func trustStatusRule() throws {
        // Verified equal to generated across timezone offsets -> .verified
        let equal = try #require(parseOKF("""
        type: concept
        generated:
          agent: bot
          timestamp: 2026-03-01T10:00:00Z
        verified:
          author: alice
          timestamp: 2026-03-01T12:00:00+02:00
        """))
        #expect(equal.trustStatus == .verified)

        // Verified after generated -> .verified
        let after = try #require(parseOKF("""
        type: concept
        generated:
          timestamp: 2026-03-01T10:00:00Z
        verified:
          timestamp: 2026-03-01T10:00:01Z
        """))
        #expect(after.trustStatus == .verified)

        // Verified before generated -> .staleVerification
        let before = try #require(parseOKF("""
        type: concept
        generated:
          agent: bot
          timestamp: 2026-03-01T10:00:01Z
        verified:
          author: alice
          timestamp: 2026-03-01T10:00:00Z
        """))
        #expect(before.trustStatus == .staleVerification)

        // Verified without generated -> .verified
        let verifiedOnly = try #require(parseOKF("""
        verified:
          author: alice
          timestamp: 2026-03-01T10:00:00Z
        """))
        #expect(verifiedOnly.trustStatus == .verified)

        // Verified author without timestamp is NOT verified
        let noTimestampWithGen = try #require(parseOKF("""
        generated:
          agent: bot
          timestamp: 2026-03-01T10:00:00Z
        verified:
          author: alice
        """))
        #expect(noTimestampWithGen.trustStatus == .generated)

        let noTimestampOnly = try #require(parseOKF("""
        verified:
          author: alice
        """))
        #expect(noTimestampOnly.trustStatus == .unknown)

        // Generated only -> .generated
        let generatedOnly = try #require(parseOKF("""
        generated:
          agent: bot
        """))
        #expect(generatedOnly.trustStatus == .generated)
    }

    @Test("Evaluates stale_after strictly relative to reference date")
    func staleAfterEvaluation() throws {
        let meta = try #require(parseOKF("""
        type: reference
        stale_after: 2026-06-01
        """))
        #expect(meta.isStale(relativeTo: Self.utc(2026, 5, 31, 23, 59, 59)) == false)
        #expect(meta.isStale(relativeTo: Self.utc(2026, 6, 1, 0, 0, 0)) == false)
        #expect(meta.isStale(relativeTo: Self.utc(2026, 6, 1, 0, 0, 1)) == true)
    }

    @Test("Parses bundle index.md with block and flow entries")
    func parsesBundleIndex() throws {
        let block = try #require(parseOKF("""
        title: Soda Knowledge
        version: "0.3.0"
        license: MIT
        entries:
          - concepts/theme.md
          - "howto/release.md"
        """))
        #expect(block.isBundle == true)
        #expect(block.version == "0.3.0")
        #expect(block.license == "MIT")
        #expect(block.entries == ["concepts/theme.md", "howto/release.md"])

        let flow = try #require(parseOKF("""
        entries: [a.md, 'b.md']
        """))
        #expect(flow.isBundle == true)
        #expect(flow.entries == ["a.md", "b.md"])
    }
}
