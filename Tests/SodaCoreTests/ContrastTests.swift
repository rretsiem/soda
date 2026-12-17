import Foundation
import SodaCore
import Testing

@Suite("Contrast")
struct ContrastTests {
    @Test("Matches published WCAG 2.x and APCA-W3 0.1.9 reference pairs")
    func referencePairs() {
        let black = RGBA(hex: 0x000000)
        let white = RGBA(hex: 0xFFFFFF)
        let gray88 = RGBA(hex: 0x888888)
        let gray77 = RGBA(hex: 0x777777)
        let gray76 = RGBA(hex: 0x767676)

        #expect(abs(Contrast.wcagRatio(black, white) - 21.0) < 0.01)
        #expect(abs(Contrast.apcaLc(text: black, background: white) - 106.04) < 0.02)

        #expect(abs(Contrast.apcaLc(text: white, background: black) - (-107.88)) < 0.02)

        #expect(abs(Contrast.apcaLc(text: gray88, background: white) - 63.06) < 0.02)

        #expect(abs(Contrast.apcaLc(text: white, background: gray88) - (-68.54)) < 0.02)

        let ratio77 = Contrast.wcagRatio(gray77, white)
        #expect(abs(ratio77 - 4.48) < 0.01)
        #expect(ratio77 < 4.5)

        let ratio76 = Contrast.wcagRatio(gray76, white)
        #expect(abs(ratio76 - 4.54) < 0.01)
        #expect(ratio76 >= 4.5)
    }
}
