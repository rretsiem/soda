import Foundation
import SodaCore
import Testing

@Suite("LinkResolver")
struct LinkResolverTests {
    private let docURL = URL(fileURLWithPath: "/tmp/repo/docs/guide.md", isDirectory: false)

    @Test("resolves http, https, and mailto as external")
    func resolvesExternalLinks() throws {
        for raw in [
            "https://example.com/docs?a=1#top",
            "http://example.com",
            "HTTPS://EXAMPLE.COM",
            "mailto:user@example.com"
        ] {
            let url = try #require(URL(string: raw))
            #expect(LinkResolver.resolve(url, documentURL: docURL) == .external(url))
        }
    }

    @Test("resolves fragment-only URLs as anchors and decodes percent escapes")
    func resolvesAnchors() throws {
        let plain = try #require(URL(string: "#getting-started"))
        #expect(LinkResolver.resolve(plain, documentURL: docURL) == .anchor("getting-started"))

        let encoded = try #require(URL(string: "#My%20Section"))
        #expect(LinkResolver.resolve(encoded, documentURL: docURL) == .anchor("My Section"))

        let empty = try #require(URL(string: "#"))
        #expect(LinkResolver.resolve(empty, documentURL: docURL) == .unsupported)
    }

    @Test("resolves relative Markdown links including dot segments, spaces, queries, and anchors")
    func resolvesRelativeMarkdownFiles() throws {
        let sibling = try #require(URL(string: "BACKLOG.md"))
        #expect(
            LinkResolver.resolve(sibling, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/repo/docs/BACKLOG.md", isDirectory: false), anchor: nil)
        )

        let dotSlash = try #require(URL(string: "./sub/page.markdown"))
        #expect(
            LinkResolver.resolve(dotSlash, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/repo/docs/sub/page.markdown", isDirectory: false), anchor: nil)
        )

        let parentWithAnchor = try #require(URL(string: "../README.md#usage"))
        #expect(
            LinkResolver.resolve(parentWithAnchor, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/repo/README.md", isDirectory: false), anchor: "usage")
        )

        let encodedSpaces = try #require(URL(string: "docs/My%20File.md"))
        #expect(
            LinkResolver.resolve(encodedSpaces, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/repo/docs/docs/My File.md", isDirectory: false), anchor: nil)
        )

        let uppercaseWithQuery = try #require(URL(string: "notes.MD?v=1#top"))
        #expect(
            LinkResolver.resolve(uppercaseWithQuery, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/repo/docs/notes.MD", isDirectory: false), anchor: "top")
        )

        let emptyAnchor = try #require(URL(string: "notes.md#"))
        #expect(
            LinkResolver.resolve(emptyAnchor, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/repo/docs/notes.md", isDirectory: false), anchor: nil)
        )
    }

    @Test("resolves trailing-slash and dot directory links as directories")
    func resolvesDirectories() throws {
        let sub = try #require(URL(string: "sub/"))
        #expect(
            LinkResolver.resolve(sub, documentURL: docURL)
                == .directory(URL(fileURLWithPath: "/tmp/repo/docs/sub", isDirectory: true))
        )

        let parent = try #require(URL(string: "../"))
        #expect(
            LinkResolver.resolve(parent, documentURL: docURL)
                == .directory(URL(fileURLWithPath: "/tmp/repo", isDirectory: true))
        )

        let current = try #require(URL(string: "."))
        #expect(
            LinkResolver.resolve(current, documentURL: docURL)
                == .directory(URL(fileURLWithPath: "/tmp/repo/docs", isDirectory: true))
        )
    }

    @Test("resolves local file URLs and rejects remote file hosts")
    func resolvesFileURLs() throws {
        let hosts = try #require(URL(string: "file:///etc/hosts"))
        #expect(
            LinkResolver.resolve(hosts, documentURL: docURL)
                == .otherFile(URL(fileURLWithPath: "/etc/hosts", isDirectory: false))
        )

        let md = try #require(URL(string: "file:///tmp/other/My%20Doc.md#intro"))
        #expect(
            LinkResolver.resolve(md, documentURL: docURL)
                == .markdownFile(URL(fileURLWithPath: "/tmp/other/My Doc.md", isDirectory: false), anchor: "intro")
        )

        let remote = try #require(URL(string: "file://evil.example/etc/hosts"))
        #expect(LinkResolver.resolve(remote, documentURL: docURL) == .unsupported)
    }

    @Test("resolves non-Markdown relative paths as otherFile")
    func resolvesOtherRelativeFiles() throws {
        let script = try #require(URL(string: "scripts/run.sh"))
        #expect(
            LinkResolver.resolve(script, documentURL: docURL)
                == .otherFile(URL(fileURLWithPath: "/tmp/repo/docs/scripts/run.sh", isDirectory: false))
        )
    }

    @Test("rejects unsupported schemes, protocol-relative URLs, and query-only links")
    func rejectsUnsupportedLinks() throws {
        for raw in [
            "javascript:alert(1)",
            "data:text/html,hi",
            "ftp://example.com/file.md",
            "//example.com/file.md",
            "?only=query"
        ] {
            let url = try #require(URL(string: raw))
            #expect(LinkResolver.resolve(url, documentURL: docURL) == .unsupported)
        }
    }

    @Test("matches heading anchors ignoring punctuation and case")
    func matchesHeadingIDs() {
        let outline = [
            OutlineHeading(id: "what-s-new", level: 2, title: "What's new"),
            OutlineHeading(id: "getting-started", level: 1, title: "Getting started!"),
            OutlineHeading(id: "custom-id", level: 2, title: "Release notes"),
            OutlineHeading(id: "setup", level: 2, title: "Setup"),
            OutlineHeading(id: "setup-1", level: 2, title: "Setup")
        ]

        #expect(LinkResolver.headingID(forAnchor: "whats-new", in: outline) == "what-s-new")
        #expect(LinkResolver.headingID(forAnchor: "#whats-new", in: outline) == "what-s-new")
        #expect(LinkResolver.headingID(forAnchor: "getting-started", in: outline) == "getting-started")
        #expect(LinkResolver.headingID(forAnchor: "release-notes", in: outline) == "custom-id")
        #expect(LinkResolver.headingID(forAnchor: "setup-1", in: outline) == "setup-1")
        #expect(LinkResolver.headingID(forAnchor: "missing", in: outline) == nil)
        #expect(LinkResolver.headingID(forAnchor: "---", in: outline) == nil)
    }
}
