import Foundation

public enum StableHash {
    private static let fnvOffsetBasis: UInt64 = 0xcbf29ce484222325
    private static let fnvPrime: UInt64 = 0x100000001b3

    public static func fnv1a64(_ string: String) -> UInt64 {
        var hash = fnvOffsetBasis
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= fnvPrime
        }
        return hash
    }

    public static func fnv1a64Hex(_ string: String) -> String {
        formatHex(fnv1a64(string))
    }

    public static func fnv1a64Hex(lines: ArraySlice<Substring>) -> String {
        var hash = fnvOffsetBasis
        var first = true
        for line in lines {
            if !first {
                hash ^= 0x0A
                hash &*= fnvPrime
            }
            first = false
            for byte in line.utf8 {
                hash ^= UInt64(byte)
                hash &*= fnvPrime
            }
        }
        return formatHex(hash)
    }

    private static func formatHex(_ value: UInt64) -> String {
        let raw = String(value, radix: 16, uppercase: false)
        if raw.count >= 16 { return raw }
        return String(repeating: "0", count: 16 - raw.count) + raw
    }
}
