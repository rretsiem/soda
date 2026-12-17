import SodaCore
import Testing

@Suite("BlockDiff")
struct BlockDiffTests {
    @Test("Append reports only the new trailing block")
    func append() {
        let old = ParsedMarkdown.parse("First paragraph.\n\nSecond paragraph.\n")
        let new = ParsedMarkdown.parse("First paragraph.\n\nSecond paragraph.\n\nThird paragraph.\n")

        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks) == [new.blocks[2].id])
    }

    @Test("Middle edit reports only the edited block")
    func middleEdit() {
        let old = ParsedMarkdown.parse("First.\n\nSecond.\n\nThird.\n")
        let new = ParsedMarkdown.parse("First.\n\nSecond edited.\n\nThird.\n")

        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks) == [new.blocks[1].id])
    }

    @Test("Insert at top reports only the inserted block")
    func insertAtTop() {
        let old = ParsedMarkdown.parse("First.\n\nSecond.\n")
        let new = ParsedMarkdown.parse("Inserted.\n\nFirst.\n\nSecond.\n")

        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks) == [new.blocks[0].id])
    }

    @Test("Delete reports no changed blocks")
    func delete() {
        let old = ParsedMarkdown.parse("First.\n\nSecond.\n\nThird.\n")
        let new = ParsedMarkdown.parse("First.\n\nThird.\n")

        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks).isEmpty)
    }

    @Test("Identical documents report no changed blocks")
    func identical() {
        let doc = ParsedMarkdown.parse("# Title\n\nBody text.\n")

        #expect(BlockDiff.changedIDs(old: doc.blocks, new: doc.blocks).isEmpty)
    }

    @Test("Duplicate paragraphs flag only the newly added copy")
    func duplicateParagraphs() {
        let old = ParsedMarkdown.parse("Repeated.\n\nRepeated.\n")
        let new = ParsedMarkdown.parse("Repeated.\n\nRepeated.\n\nRepeated.\n")

        #expect(BlockDiff.changedIDs(old: old.blocks, new: old.blocks).isEmpty)
        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks) == [new.blocks[2].id])
    }

    @Test("Heading level change is reported even when slug ID is unchanged")
    func headingLevelChange() {
        let old = ParsedMarkdown.parse("# Overview\n\nBody.\n")
        let new = ParsedMarkdown.parse("## Overview\n\nBody.\n")

        #expect(old.blocks[0].id == "overview")
        #expect(new.blocks[0].id == "overview")
        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks) == ["overview"])
    }

    @Test("Multiple changes are returned in document order")
    func multipleChangesPreserveOrder() {
        let old = ParsedMarkdown.parse("Alpha.\n\nBeta.\n")
        let new = ParsedMarkdown.parse("Intro.\n\nAlpha.\n\nBeta.\n\nOutro.\n")

        #expect(BlockDiff.changedIDs(old: old.blocks, new: new.blocks) == [new.blocks[0].id, new.blocks[3].id])
    }
}
