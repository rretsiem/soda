import Foundation
import SodaCore
import Testing

@Suite("SyntaxHighlighter")
struct SyntaxHighlighterTests {
    @Test("SyntaxHighlighter preserves exact text and tags keywords, strings, comments, and diffs")
    func syntaxHighlighterCoversCommonLanguagesAndDiffs() {
        let swift = "let name = \"Soda\" // fast\n"
        let swiftTokens = SyntaxHighlighter.highlight(swift, language: "swift")
        #expect(swiftTokens.map(\.text).joined() == swift)
        #expect(swiftTokens.contains(SyntaxToken(text: "let", kind: .keyword)))
        #expect(swiftTokens.contains(SyntaxToken(text: "\"Soda\"", kind: .string)))
        #expect(swiftTokens.contains(SyntaxToken(text: "// fast", kind: .comment)))

        // Keywords inside comments or strings must not be tokenized as keywords.
        let guarded = "// let return\n\"if else\""
        let guardedTokens = SyntaxHighlighter.highlight(guarded, language: "swift")
        #expect(!guardedTokens.contains(where: { $0.kind == .keyword }))

        let diff = "--- a/file.md\n+++ b/file.md\n@@ -1,2 +1,2 @@\n-old\n+new\n same"
        let diffTokens = SyntaxHighlighter.highlight(diff, language: "diff")
        #expect(diffTokens.map(\.kind) == [.diffMeta, .diffMeta, .diffHunk, .diffRemoved, .diffAdded, .plain])
        #expect(diffTokens.map(\.text).joined() == diff)

        let unknown = "plain text 123"
        #expect(SyntaxHighlighter.highlight(unknown, language: "unknown") == [SyntaxToken(text: unknown, kind: .plain)])
    }

    @Test("HTML highlighter does not catastrophically backtrack on unclosed backslash-heavy quotes")
    func htmlHighlighterAvoidsBacktracking() {
        let evil = "<div title=\"" + String(repeating: "\\", count: 60)
        let tokens = SyntaxHighlighter.highlight(evil, language: "html")
        #expect(tokens.map(\.text).joined() == evil)
    }
}
