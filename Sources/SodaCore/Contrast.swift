import Foundation

public enum Contrast {
    /// WCAG 2.x contrast ratio in `1.0...21.0`. Expects opaque sRGB inputs.
    public static func wcagRatio(_ first: RGBA, _ second: RGBA) -> Double {
        let l1 = wcagLuminance(first)
        let l2 = wcagLuminance(second)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    /// APCA-W3 0.1.9 signed lightness contrast (`Lc`). Positive for dark text on light background.
    /// Expects opaque sRGB inputs.
    public static func apcaLc(text: RGBA, background: RGBA) -> Double {
        let blkThrs = 0.022
        let blkClmp = 1.414
        let deltaYMin = 0.0005
        let scaleBoW = 1.14
        let scaleWoB = 1.14
        let loClip = 0.1
        let loOffset = 0.027

        var yTxt = apcaLuminance(text)
        var yBG = apcaLuminance(background)
        if yTxt <= blkThrs { yTxt += pow(blkThrs - yTxt, blkClmp) }
        if yBG <= blkThrs { yBG += pow(blkThrs - yBG, blkClmp) }

        guard abs(yBG - yTxt) >= deltaYMin else { return 0 }

        if yBG > yTxt {
            let sapc = (pow(yBG, 0.56) - pow(yTxt, 0.57)) * scaleBoW
            return sapc < loClip ? 0 : (sapc - loOffset) * 100.0
        } else {
            let sapc = (pow(yBG, 0.65) - pow(yTxt, 0.62)) * scaleWoB
            return sapc > -loClip ? 0 : (sapc + loOffset) * 100.0
        }
    }

    private static func wcagLuminance(_ color: RGBA) -> Double {
        func linearize(_ channel: Double) -> Double {
            let c = min(max(channel, 0), 1)
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(color.r) + 0.7152 * linearize(color.g) + 0.0722 * linearize(color.b)
    }

    private static func apcaLuminance(_ color: RGBA) -> Double {
        let r = pow(min(max(color.r, 0), 1), 2.4)
        let g = pow(min(max(color.g, 0), 1), 2.4)
        let b = pow(min(max(color.b, 0), 1), 2.4)
        return 0.2126729 * r + 0.7151522 * g + 0.0721750 * b
    }
}
