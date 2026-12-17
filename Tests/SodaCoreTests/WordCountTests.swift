import SodaCore
import Testing

@Suite("WordCount")
struct WordCountTests {
    @Test("Counts words across plain, markdown, code, and table text")
    func countsWords() {
        #expect(WordCount.count("") == 0)
        #expect(WordCount.count("# Hello world\n\n- one\n- two") == 4)
        #expect(WordCount.count("`code` and **bold**") == 3)
        #expect(WordCount.count("| Engine | RAM |") == 2)
        #expect(WordCount.count("   \n\t --- ") == 0)
    }
}
