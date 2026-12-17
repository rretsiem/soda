import Foundation
import SodaCore
import Testing

@Suite("Frontmatter")
struct FrontmatterTests {
    @Test("Parses fields in order, strips matching quotes, and preserves raw block")
    func parsesFieldsAndQuotes() {
        let source = """
        ---
        title: "Hello: World"
        author: 'René'
        mismatched: "keep'
        url: https://example.com
        empty:
        # ignored comment
        ---
        # Body
        """

        let result = Frontmatter.split(source)
        #expect(result.frontmatter?.fields == [
            Frontmatter.Field(key: "title", value: "Hello: World"),
            Frontmatter.Field(key: "author", value: "René"),
            Frontmatter.Field(key: "mismatched", value: "\"keep'"),
            Frontmatter.Field(key: "url", value: "https://example.com"),
            Frontmatter.Field(key: "empty", value: ""),
        ])
        #expect(result.frontmatter?.raw == """
        title: "Hello: World"
        author: 'René'
        mismatched: "keep'
        url: https://example.com
        empty:
        # ignored comment

        """)
        #expect(result.body == "\n\n\n\n\n\n\n\n# Body")
    }

    @Test("Appends indented lines and list items to the current field")
    func parsesMultilineAndListValues() {
        let source = """
        ---
        summary: First line
          second line
        tags:
          - swift
          - macos
        items:
        - one
        - two
        ---
        Body
        """

        let result = Frontmatter.split(source)
        #expect(result.frontmatter?.fields == [
            Frontmatter.Field(key: "summary", value: "First line\nsecond line"),
            Frontmatter.Field(key: "tags", value: "- swift\n- macos"),
            Frontmatter.Field(key: "items", value: "- one\n- two"),
        ])
        #expect(result.body == "\n\n\n\n\n\n\n\n\n\nBody")
    }

    @Test("Accepts dots closing fence, trailing spaces on fences, and leading BOM")
    func acceptsDotsFenceTrailingSpacesAndBOM() {
        let source = "\u{FEFF}---   \ntitle: Note\n...  \nContent\n"
        let result = Frontmatter.split(source)

        #expect(result.frontmatter?.fields == [Frontmatter.Field(key: "title", value: "Note")])
        #expect(result.body == "\n\n\nContent\n")
    }

    @Test("Returns nil and original source when absent, empty, unterminated, or mid-document")
    func rejectsNonFrontmatter() {
        let plain = "# Heading\n\n---\n\nText\n"
        #expect(Frontmatter.split(plain).frontmatter == nil)
        #expect(Frontmatter.split(plain).body == plain)

        let empty = "---\n---\nBody\n"
        #expect(Frontmatter.split(empty).frontmatter == nil)
        #expect(Frontmatter.split(empty).body == empty)

        let blankOnly = "---\n   \n---\nBody\n"
        #expect(Frontmatter.split(blankOnly).frontmatter == nil)
        #expect(Frontmatter.split(blankOnly).body == blankOnly)

        let unterminated = "---\ntitle: Draft\nBody\n"
        #expect(Frontmatter.split(unterminated).frontmatter == nil)
        #expect(Frontmatter.split(unterminated).body == unterminated)

        let leadingBlank = "\n---\ntitle: Later\n---\n"
        #expect(Frontmatter.split(leadingBlank).frontmatter == nil)
        #expect(Frontmatter.split(leadingBlank).body == leadingBlank)
    }

    @Test("Handles frontmatter-only files and leaves mid-document thematic breaks intact")
    func frontmatterOnlyAndLaterBreak() {
        let only = "---\ntitle: Solo\n---"
        let onlyResult = Frontmatter.split(only)
        #expect(onlyResult.frontmatter?.fields == [Frontmatter.Field(key: "title", value: "Solo")])
        #expect(onlyResult.body == "\n\n")

        let withBreak = "---\ntitle: Doc\n---\nAbove\n\n---\n\nBelow\n"
        let parsed = ParsedMarkdown.parse(withBreak)
        #expect(parsed.frontmatter?.fields == [Frontmatter.Field(key: "title", value: "Doc")])
        #expect(parsed.blocks.count == 3)
        if case .thematicBreak = parsed.blocks[1] {
            // expected
        } else {
            Issue.record("Expected thematic break at index 1")
        }
    }

    @Test("Preserves CRLF line endings and keeps TaskCheckbox.sourceLine exact for TaskToggler")
    func preservesLineNumbersForTaskToggler() {
        let lfSource = "---\ntitle: Tasks\nstatus: open\n---\n\n- [ ] First\n- [x] Second\n"
        let lfParsed = ParsedMarkdown.parse(lfSource)
        guard case .list(_, _, _, let lfItems) = lfParsed.blocks.first else {
            Issue.record("Expected task list in LF document")
            return
        }
        #expect(lfItems[0].checkbox == TaskCheckbox(isChecked: false, sourceLine: 6))
        #expect(lfItems[1].checkbox == TaskCheckbox(isChecked: true, sourceLine: 7))

        let lfToggled = TaskToggler.toggleCheckbox(in: lfSource, atLine: lfItems[0].checkbox!.sourceLine)
        #expect(lfToggled == "---\ntitle: Tasks\nstatus: open\n---\n\n- [x] First\n- [x] Second\n")

        let crlfSource = "---\r\ntitle: Tasks\r\n---\r\n- [ ] Win\r\n"
        let crlfSplit = Frontmatter.split(crlfSource)
        #expect(crlfSplit.body == "\r\n\r\n\r\n- [ ] Win\r\n")

        let crlfParsed = ParsedMarkdown.parse(crlfSource)
        guard case .list(_, _, _, let crlfItems) = crlfParsed.blocks.first else {
            Issue.record("Expected task list in CRLF document")
            return
        }
        #expect(crlfItems[0].checkbox == TaskCheckbox(isChecked: false, sourceLine: 4))

        let crlfToggled = TaskToggler.toggleCheckbox(in: crlfSource, atLine: 4)
        #expect(crlfToggled == "---\r\ntitle: Tasks\r\n---\r\n- [x] Win\r\n")
    }
}
