import CoreGraphics
import SwiftUI

#if canImport(AppKit)
import AppKit
typealias PlatformImage = NSImage

extension Image {
    init(platformImage: PlatformImage) {
        self.init(nsImage: platformImage)
    }
}

nonisolated func makePlatformImage(cgImage: CGImage) -> PlatformImage {
    NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
}

@MainActor
func copyToPasteboard(_ string: String) {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString(string, forType: .string)
}

let platformSupportsHover = true
#elseif canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage

extension Image {
    init(platformImage: PlatformImage) {
        self.init(uiImage: platformImage)
    }
}

nonisolated func makePlatformImage(cgImage: CGImage) -> PlatformImage {
    UIImage(cgImage: cgImage)
}

@MainActor
func copyToPasteboard(_ string: String) {
    UIPasteboard.general.string = string
}

let platformSupportsHover = false
#endif
