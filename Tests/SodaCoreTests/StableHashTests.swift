import SodaCore
import Testing

@Suite("StableHash")
struct StableHashTests {
    @Test("Matches FNV-1a 64-bit reference vectors")
    func fnv1a64Vectors() {
        #expect(StableHash.fnv1a64Hex("") == "cbf29ce484222325")
        #expect(StableHash.fnv1a64Hex("a") == "af63dc4c8601ec8c")
        #expect(StableHash.fnv1a64("") == 0xcbf29ce484222325)
        #expect(StableHash.fnv1a64("a") == 0xaf63dc4c8601ec8c)
    }
}
