import Foundation
import SodaCore
import Testing

@Suite("FindMatcher")
struct FindMatcherTests {
    @Test("Returns empty for empty query or empty text")
    func emptyInputs() {
        #expect(FindMatcher.ranges(in: "hello", query: "").isEmpty)
        #expect(FindMatcher.ranges(in: "", query: "a").isEmpty)
        #expect(FindMatcher.matches(in: ParsedMarkdown.parse("hello").blocks, query: "").isEmpty)
    }

    @Test("Matches case- and diacritic-insensitively on the original string")
    func diacriticAndCaseInsensitive() {
        let accent = "É"
        let single = FindMatcher.ranges(in: accent, query: "e")
        #expect(single.count == 1)
        #expect(String(accent[single[0]]) == "É")

        let text = "Café and CAFE"
        let ranges = FindMatcher.ranges(in: text, query: "cafe")
        #expect(ranges.map { String(text[$0]) } == ["Café", "CAFE"])

        let turkish = "İstanbul"
        let sRanges = FindMatcher.ranges(in: turkish, query: "s")
        #expect(sRanges.map { String(turkish[$0]) } == ["s"])
    }

    @Test("Overlapping query yields non-overlapping matches")
    func overlappingQuery() {
        let text = "aaa"
        let ranges = FindMatcher.ranges(in: text, query: "aa")
        #expect(ranges.count == 1)
        #expect(ranges[0].lowerBound == text.startIndex)
        #expect(String(text[ranges[0]]) == "aa")
    }

    @Test("Counts across heading, paragraph, table, and code block in render order")
    func countsAcrossBlocks() {
        let md = """
        # Soda guide

        Soda is fast, really soda fast.

        | Tool | Note |
        | --- | --- |
        | App | soda |

        ```swift
        let name = "soda"
        ```
        """
        let parsed = ParsedMarkdown.parse(md)
        let matches = FindMatcher.matches(in: parsed.blocks, query: "soda")

        #expect(matches.count == 5)
        #expect(matches.map(\.ordinalInRun) == [0, 0, 1, 0, 0])
        #expect(matches[0].runID == "soda-guide")
        #expect(matches[1].runID == matches[2].runID)
        #expect(matches[3].runID == "\(parsed.blocks[2].id)/r0/c1")
        #expect(matches[4].runID == parsed.blocks[3].id)
    }

    @Test("Matches diff lines using line run IDs and skips mermaid and images")
    func diffAndExcludedBlocks() {
        let md = """
        ![needle](pic.png)

        ```mermaid
        graph TD
        A[needle]
        ```

        ```diff
        -old needle
        +new needle
        ```
        """
        let parsed = ParsedMarkdown.parse(md)
        let diffBlockID = parsed.blocks[2].id
        let matches = FindMatcher.matches(in: parsed.blocks, query: "needle")

        #expect(matches == [
            FindMatch(blockID: diffBlockID, runID: "\(diffBlockID)/L0", ordinalInRun: 0),
            FindMatch(blockID: diffBlockID, runID: "\(diffBlockID)/L1", ordinalInRun: 0)
        ])
    }

    @Test("Nested list and blockquote matches anchor blockID to top-level block")
    func nestedBlocksUseTopLevelID() {
        let md = """
        > quoted hit

        - list hit
        """
        let parsed = ParsedMarkdown.parse(md)
        let matches = FindMatcher.matches(in: parsed.blocks, query: "hit")

        #expect(matches.count == 2)
        #expect(matches[0].blockID == parsed.blocks[0].id)
        #expect(matches[0].runID == "\(parsed.blocks[0].id)/0")
        #expect(matches[1].blockID == parsed.blocks[1].id)
        #expect(matches[1].runID == "\(parsed.blocks[1].id)/0/0")
    }
}
