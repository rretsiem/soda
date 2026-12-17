import Foundation
import SodaCore
import Testing

@Suite("MarkdownDocument")
struct MarkdownDocumentTests {
    @Test("Parses headings, duplicate slugs, tasks, tables, and code blocks")
    func parsesMarkdownDocument() {
        let md = """
        # Soda

        ## Notes

        - [ ] Ship v1
        - [x] Ditch Electron

        ## Notes

        ```swift
        let fast = true
        ```

        | Engine | RAM |
        | :--- | ---: |
        | Native | 25 MB |
        """

        let parsed = ParsedMarkdown.parse(md)

        #expect(parsed.frontmatter == nil)
        #expect(parsed.outline.map(\.title) == ["Soda", "Notes", "Notes"])
        #expect(parsed.outline.map(\.id) == ["soda", "notes", "notes-1"])
        #expect(parsed.outline.map(\.level) == [1, 2, 2])

        guard case .list(let listID, false, 1, let items) = parsed.blocks[2] else {
            Issue.record("Expected unordered task list at index 2")
            return
        }
        #expect(listID.hasPrefix("ul-"))
        #expect(items.count == 2)
        #expect(items[0].id == "\(listID)/0")
        #expect(items[1].id == "\(listID)/1")
        #expect(items[0].blocks[0].id == "\(listID)/0/0")
        #expect(items[0].checkbox == TaskCheckbox(isChecked: false, sourceLine: 5))
        #expect(items[1].checkbox == TaskCheckbox(isChecked: true, sourceLine: 6))

        guard case .codeBlock(let codeID, let lang, let code) = parsed.blocks[4] else {
            Issue.record("Expected code block at index 4")
            return
        }
        #expect(codeID.hasPrefix("code-"))
        #expect(lang == "swift")
        #expect(code == "let fast = true")
        #expect(parsed.sourceLines[codeID] == 10...12)

        guard case .table(let tableID, let headers, let alignments, let rows) = parsed.blocks[5] else {
            Issue.record("Expected table at index 5")
            return
        }
        #expect(tableID.hasPrefix("table-"))
        #expect(headers.count == 2)
        #expect(alignments == [.leading, .trailing])
        #expect(rows.count == 1)
    }

    @Test("Assigns stable content-derived IDs with duplicate suffixes and survives insertions")
    func stableBlockIDs() {
        let before = ParsedMarkdown.parse("Same paragraph.\n\nSame paragraph.\n\nSame paragraph.\n\n> Quoted line\n")
        let p0 = before.blocks[0].id
        let p1 = before.blocks[1].id
        let p2 = before.blocks[2].id
        #expect(p0.hasPrefix("p-"))
        #expect(p0.count == 2 + 16)
        #expect(p1 == "\(p0)~2")
        #expect(p2 == "\(p0)~3")

        let quote = before.blocks[3]
        #expect(quote.id.hasPrefix("quote-"))
        if case .blockQuote(let qid, let children) = quote {
            #expect(children[0].id == "\(qid)/0")
        } else {
            Issue.record("Expected blockQuote")
        }

        let after = ParsedMarkdown.parse("Inserted first.\n\nSame paragraph.\n\n> Quoted line\n")
        #expect(after.blocks[1].id == p0)
        #expect(after.blocks[2].id == quote.id)
    }

    @Test("Exposes plainText and percent-encodes links containing spaces")
    func plainTextAndSpaceLinks() {
        let md = "See [my guide](<docs/my guide.md#intro section>).\n"
        let parsed = ParsedMarkdown.parse(md)
        guard case .paragraph(_, let content) = parsed.blocks.first else {
            Issue.record("Expected paragraph")
            return
        }
        #expect(parsed.blocks[0].plainText == "See my guide.")
        let links = content.runs.compactMap(\.link)
        #expect(links.count == 1)
        #expect(links[0].absoluteString == "docs/my%20guide.md#intro%20section")
    }
}
