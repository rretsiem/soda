import Foundation
import SodaCore
import Testing

@Suite("ReviewComments")
struct ReviewCommentsTests {
    @Test("Identifies Soda HTML comments and rejects ordinary HTML comments")
    func identifiesSodaComments() {
        #expect(ReviewComments.isSodaComment("<!-- soda: check this -->"))
        #expect(ReviewComments.isSodaComment("  <!--soda:tight-->  \n"))
        #expect(ReviewComments.isSodaComment("<!-- soda:\nline one\nline two\n-->"))
        #expect(ReviewComments.isSodaComment("<!-- soda\nline one\n-->"))
        #expect(ReviewComments.isSodaComment("<!-- soda\r\nline one\r\n-->"))

        #expect(!ReviewComments.isSodaComment("<!-- TODO -->"))
        #expect(!ReviewComments.isSodaComment("<!-- soda pop -->"))
        #expect(!ReviewComments.isSodaComment("<!-- sodas: nope -->"))
        #expect(!ReviewComments.isSodaComment("<!-- -->"))
        #expect(!ReviewComments.isSodaComment("<!-->"))
        #expect(!ReviewComments.isSodaComment("<!-- soda: a --> <!-- TODO -->"))
        #expect(!ReviewComments.isSodaComment("<p>not a comment</p>"))
    }

    @Test("Skips Soda HTML comments during Markdown parsing while keeping ordinary HTML blocks")
    func skipsSodaCommentsWhenParsing() {
        let md = """
        # Title

        Intro paragraph.
        <!-- soda: Tighten this intro -->

        <!-- TODO: keep me -->
        """

        let parsed = ParsedMarkdown.parse(md)
        #expect(parsed.blocks.count == 3)
        guard case .heading(_, 1, _, "Title") = parsed.blocks[0] else {
            Issue.record("Expected heading at index 0")
            return
        }
        guard case .paragraph(_, _) = parsed.blocks[1] else {
            Issue.record("Expected paragraph at index 1")
            return
        }
        guard case .codeBlock(_, "html", "<!-- TODO: keep me -->") = parsed.blocks[2] else {
            Issue.record("Expected ordinary HTML comment block at index 2")
            return
        }
    }

    @Test("Extracts single-line, multi-line, and top-of-document comments while associating preceding blocks")
    func extractsCommentsWithBlockAssociation() {
        let md = """
        <!-- soda: Top note -->
        # Heading

        First paragraph.
        <!-- soda: Clarify backoff -->

        Second paragraph.
        <!-- soda:
        Line one
        Line two
        -->
        """

        let parsed = ParsedMarkdown.parse(md)
        let firstParagraphID = parsed.blocks[1].id
        let secondParagraphID = parsed.blocks[2].id

        let comments = ReviewComments.extract(from: md, sourceLines: parsed.sourceLines)
        #expect(comments.count == 3)

        #expect(comments[0].lineRange == 1...1)
        #expect(comments[0].blockID == nil)
        #expect(comments[0].text == "Top note")

        #expect(comments[1].lineRange == 5...5)
        #expect(comments[1].blockID == firstParagraphID)
        #expect(comments[1].text == "Clarify backoff")

        #expect(comments[2].lineRange == 8...11)
        #expect(comments[2].blockID == secondParagraphID)
        #expect(comments[2].text == "Line one\nLine two")
    }

    @Test("Ignores comments inside fenced code blocks and ordinary HTML comments")
    func ignoresFencedCodeAndNestedComments() {
        let md = """
        ```markdown
        <!-- soda: inside backtick fence -->
        ```

        ~~~html
        <!-- soda: inside tilde fence -->
        ~~~

        <!--
        <!-- soda: inside ordinary HTML comment -->
        -->

        Real paragraph.
        <!-- soda: Real comment -->
        """

        let parsed = ParsedMarkdown.parse(md)
        let comments = ReviewComments.extract(from: md, sourceLines: parsed.sourceLines)
        #expect(comments.count == 1)
        #expect(comments[0].text == "Real comment")
        #expect(comments[0].lineRange == 14...14)
    }

    @Test("Inserts, updates, and removes comments while preserving LF and CRLF line endings")
    func insertUpdateRemovePreservesLineEndings() {
        let crlf = "# Title\r\n\r\nBody line.\r\n"
        let inserted = ReviewComments.insert(comment: "Fix typo", afterLine: 3, in: crlf)
        #expect(inserted == "# Title\r\n\r\nBody line.\r\n<!-- soda: Fix typo -->\r\n")

        let extracted = ReviewComments.extract(from: inserted!, sourceLines: ["body": 3...3])
        #expect(extracted.count == 1)
        #expect(extracted[0].lineRange == 4...4)

        let updated = ReviewComments.update(comment: extracted[0], newText: "Updated text", in: inserted!)
        #expect(updated == "# Title\r\n\r\nBody line.\r\n<!-- soda: Updated text -->\r\n")

        // Stale comment text must not silently delete a modified or shifted line.
        #expect(ReviewComments.remove(comment: extracted[0], in: updated!) == nil)
        #expect(ReviewComments.update(comment: extracted[0], newText: "Overwrite", in: "# Title\r\n\r\nBody line.\r\nKeep me\r\n") == nil)

        let updatedComment = ReviewComments.extract(from: updated!, sourceLines: ["body": 3...3])[0]
        let removed = ReviewComments.remove(comment: updatedComment, in: updated!)
        #expect(removed == crlf)

        // No trailing newline round-trip
        let noTrailing = "Only line"
        let appended = ReviewComments.insert(comment: "Note", afterLine: 1, in: noTrailing)
        #expect(appended == "Only line\n<!-- soda: Note -->")
        let appendedComment = ReviewComments.extract(from: appended!, sourceLines: ["only": 1...1])[0]
        #expect(ReviewComments.remove(comment: appendedComment, in: appended!) == noTrailing)

        // Out-of-bounds and empty inputs return nil
        #expect(ReviewComments.insert(comment: "   \n  ", afterLine: 1, in: noTrailing) == nil)
        #expect(ReviewComments.insert(comment: "Note", afterLine: 0, in: noTrailing) == nil)
        #expect(ReviewComments.insert(comment: "Note", afterLine: 5, in: noTrailing) == nil)
        #expect(ReviewComments.update(comment: appendedComment, newText: "  ", in: appended!) == nil)
    }

    @Test("Escapes embedded --> and normalizes newlines when writing comments")
    func escapesClosingTokenAndNormalizesNewlines() {
        let source = "Alpha.\n"
        let inserted = ReviewComments.insert(
            comment: "First line\r\n  A --> B  \nLast",
            afterLine: 1,
            in: source
        )
        #expect(inserted == "Alpha.\n<!-- soda: First line A --&gt; B Last -->\n")

        let parsed = ParsedMarkdown.parse(inserted!)
        #expect(parsed.blocks.count == 1)
        let comments = ReviewComments.extract(from: inserted!, sourceLines: parsed.sourceLines)
        #expect(comments.count == 1)
        #expect(comments[0].text == "First line A --&gt; B Last")
    }

    @Test("Removes all Soda comments while leaving unrelated HTML comments intact")
    func removesAllSodaCommentsOnly() {
        let source = """
        <!-- TODO: keep -->
        First.
        <!-- soda: one -->
        Second.
        <!-- soda:
        two
        -->
        <!-- another normal comment -->
        """

        let cleaned = ReviewComments.removeAll(in: source, sourceLines: [:])
        #expect(cleaned == """
        <!-- TODO: keep -->
        First.
        Second.
        <!-- another normal comment -->
        """)
    }

    @Test("Formats review feedback for an agent with truncated excerpts and top-of-document label")
    func formatsReviewFeedback() {
        let longLine = String(repeating: "word ", count: 50).trimmingCharacters(in: .whitespaces)
        let source = "<!-- soda: General note -->\n# Heading\n\n\(longLine)\n<!-- soda: Shorten this -->\n"
        let sourceLines: [String: ClosedRange<Int>] = [
            "heading": 2...2,
            "p-long": 4...4
        ]
        let comments = ReviewComments.extract(from: source, sourceLines: sourceLines)

        let formatted = ReviewFeedback.format(
            fileName: "spec.md",
            path: "/tmp/spec.md",
            comments: comments,
            sourceLines: sourceLines,
            source: source
        )

        let expectedExcerpt = String(longLine.prefix(199)) + "…"
        let expected = """
        Review comments for `spec.md` (/tmp/spec.md):

        1. (document top):
           General note

        2. Line 4:
           > \(expectedExcerpt)
           Shorten this
        """
        #expect(formatted == expected)
        #expect(ReviewFeedback.format(fileName: "spec.md", path: "/tmp/spec.md", comments: [], sourceLines: [:], source: source) == "")
    }
}
