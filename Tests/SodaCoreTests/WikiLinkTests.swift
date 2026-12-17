import Foundation
import SodaCore
import Testing

@Suite("WikiLink")
struct WikiLinkTests {
    @Test("Tokenizes plain text, links, aliases, anchors, and embeds")
    func tokenizesWikiLinks() {
        let input = "See [[Note]], [[Note|Alias]], [[Note#Heading]], [[Note#Heading|Label]], [[#Local]], and ![[pic.png]]."
        let tokens = WikiLinkParser.parseTokens(in: input)

        #expect(tokens == [
            .text("See "),
            .link(WikiLink(target: "Note")),
            .text(", "),
            .link(WikiLink(target: "Note", alias: "Alias")),
            .text(", "),
            .link(WikiLink(target: "Note", anchor: "Heading")),
            .text(", "),
            .link(WikiLink(target: "Note", anchor: "Heading", alias: "Label")),
            .text(", "),
            .link(WikiLink(target: "", anchor: "Local")),
            .text(", and "),
            .link(WikiLink(target: "pic.png", isEmbed: true)),
            .text("."),
        ])
    }

    @Test("Leaves malformed or empty wikilinks as literal text")
    func leavesMalformedAsText() {
        #expect(WikiLinkParser.parseTokens(in: "[] [[]] [[|]] [[#]] [[unclosed") == [
            .text("[] [[]] [[|]] [[#]] [[unclosed")
        ])
        #expect(WikiLinkParser.parseTokens(in: "[[line1\nline2]]") == [
            .text("[[line1\nline2]]")
        ])
    }

    @Test("Encodes wikilinks into soda-wiki URLs")
    func encodesURLs() {
        #expect(WikiLinkParser.url(for: WikiLink(target: "My Note"))?.absoluteString == "soda-wiki://open?t=My%20Note")
        #expect(
            WikiLinkParser.url(for: WikiLink(target: "Note", anchor: "Top Section"))?.absoluteString
                == "soda-wiki://open?t=Note&a=Top%20Section"
        )
        #expect(
            WikiLinkParser.url(for: WikiLink(target: "", anchor: "Heading"))?.absoluteString
                == "soda-wiki://open?t=&a=Heading"
        )
        #expect(WikiLinkParser.url(for: WikiLink(target: "")) == nil)
    }

    @Test("Resolves case-insensitive shortest path in vault, falling back to sibling .md")
    func resolvesShortestPathAndFallback() {
        let doc = URL(fileURLWithPath: "/vault/docs/Index.md")
        let deep = URL(fileURLWithPath: "/vault/archive/2025/note.md")
        let shallow = URL(fileURLWithPath: "/vault/Note.md")
        let folderNote = URL(fileURLWithPath: "/vault/guides/Setup.md")
        let vault = [deep, shallow, folderNote]

        #expect(WikiLinkResolver.resolve(target: "note", documentURL: doc, vaultFiles: vault) == shallow)
        #expect(WikiLinkResolver.resolve(target: "guides/setup", documentURL: doc, vaultFiles: vault) == folderNote)
        #expect(
            WikiLinkResolver.resolve(target: "Missing", documentURL: doc, vaultFiles: vault)
                == URL(fileURLWithPath: "/vault/docs/Missing.md")
        )
        #expect(
            WikiLinkResolver.resolve(target: "diagram.png", documentURL: doc, vaultFiles: vault)
                == URL(fileURLWithPath: "/vault/docs/diagram.png")
        )
        #expect(WikiLinkResolver.resolve(target: "", documentURL: doc, vaultFiles: vault) == nil)
    }

    @Test("LinkResolver handles soda-wiki scheme for files, anchors, non-markdown, and empty")
    func linkResolverHandlesWikiScheme() {
        let doc = URL(fileURLWithPath: "/vault/Index.md")
        let target = URL(fileURLWithPath: "/vault/Guide.md")

        #expect(
            LinkResolver.resolve(URL(string: "soda-wiki://open?t=&a=Intro")!, documentURL: doc, vaultFiles: [target])
                == .anchor("Intro")
        )
        #expect(
            LinkResolver.resolve(URL(string: "soda-wiki://open?t=guide&a=Step%201")!, documentURL: doc, vaultFiles: [target])
                == .markdownFile(target, anchor: "Step 1")
        )
        #expect(
            LinkResolver.resolve(URL(string: "soda-wiki://open?t=photo.png")!, documentURL: doc, vaultFiles: [target])
                == .otherFile(URL(fileURLWithPath: "/vault/photo.png"))
        )
        #expect(
            LinkResolver.resolve(URL(string: "soda-wiki://open?t=")!, documentURL: doc, vaultFiles: [target])
                == .unsupported
        )
    }

    @Test("Expands wikilinks in prose and standalone image embeds, ignoring inline and fenced code")
    func parsesMarkdownWithWikiLinks() {
        let md = """
        Read [[Guide#Install|the guide]] and [[#Summary]] but not `[[InlineCode]]`.

        ![[assets/diagram.png]]

        ```markdown
        [[FencedCode]]
        ```
        """

        let parsed = ParsedMarkdown.parse(md)
        #expect(parsed.blocks.count == 3)

        guard case .paragraph(_, let content) = parsed.blocks[0] else {
            Issue.record("Expected paragraph at index 0")
            return
        }
        #expect(String(content.characters) == "Read the guide and #Summary but not [[InlineCode]].")

        let linkedRuns = content.runs.compactMap { run -> String? in
            guard let url = run.link else { return nil }
            return "\(String(content[run.range].characters)) -> \(url.absoluteString)"
        }
        #expect(linkedRuns == [
            "the guide -> soda-wiki://open?t=Guide&a=Install",
            "#Summary -> soda-wiki://open?t=&a=Summary",
        ])

        let inlineCodeRuns = content.runs.filter { $0.inlinePresentationIntent?.contains(.code) == true }
        #expect(inlineCodeRuns.map { String(content[$0.range].characters) } == ["[[InlineCode]]"])
        #expect(inlineCodeRuns.allSatisfy { $0.link == nil })

        guard case .image(_, let source, let alt) = parsed.blocks[1] else {
            Issue.record("Expected standalone image block at index 1")
            return
        }
        #expect(source == "assets/diagram.png")
        #expect(alt == "")

        guard case .codeBlock(_, let lang, let code) = parsed.blocks[2] else {
            Issue.record("Expected code block at index 2")
            return
        }
        #expect(lang == "markdown")
        #expect(code == "[[FencedCode]]")
    }
}
