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
        String(format: "%016llx", fnv1a64(string))
    }
}
