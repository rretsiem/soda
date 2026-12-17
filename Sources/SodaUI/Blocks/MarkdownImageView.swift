import AppKit
import ImageIO
import SodaCore
import SwiftUI

private enum LocalImageCache {
    // NSCache is documented thread-safe; NSImage backed by decoded CGImage is read-only here.
    nonisolated(unsafe) static let shared: NSCache<NSURL, NSImage> = {
        let cache = NSCache<NSURL, NSImage>()
        cache.countLimit = 48
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    nonisolated static func load(from url: URL, maxPixelDimension: Int = 2400) -> NSImage? {
        let key = url as NSURL
        if let cached = shared.object(forKey: key) {
            return cached
        }
        guard !Task.isCancelled else { return nil }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelDimension
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let image = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        shared.setObject(image, forKey: key, cost: cgImage.bytesPerRow * cgImage.height)
        return image
    }
}

struct MarkdownImageView: View {
    let source: String
    let alt: String

    @Environment(\.reader) private var reader
    @State private var loadedImage: NSImage?
    @State private var loadFailed = false

    private var palette: ThemePalette { reader.palette }

    var body: some View {
        let localURL = isRemote ? nil : resolveLocalURL()
        Group {
            if let remoteURL = URL(string: source), isRemote {
                AsyncImage(url: remoteURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .accessibilityLabel(alt.isEmpty ? source : alt)
                    case .failure:
                        imageFallback
                    default:
                        ProgressView()
                            .frame(height: 80)
                    }
                }
            } else if let nsImage = loadedImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .accessibilityLabel(alt.isEmpty ? source : alt)
            } else if localURL != nil && !loadFailed {
                Color.clear
                    .frame(height: 80)
            } else {
                imageFallback
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: localURL) {
            guard let localURL else {
                loadedImage = nil
                loadFailed = false
                return
            }
            if let cached = LocalImageCache.shared.object(forKey: localURL as NSURL) {
                loadedImage = cached
                loadFailed = false
                return
            }
            let image = await loadOffMain(localURL)
            guard !Task.isCancelled else { return }
            loadedImage = image
            loadFailed = (image == nil)
        }
    }

    private var isRemote: Bool {
        guard let url = URL(string: source), let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    nonisolated private func loadOffMain(_ url: URL) async -> NSImage? {
        let worker = Task.detached(priority: .userInitiated) {
            LocalImageCache.load(from: url)
        }
        return await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    private var imageFallback: some View {
        Label(alt.isEmpty ? source : alt, systemImage: "photo")
            .font(reader.typography.fallbackLabelFont())
            .foregroundStyle(palette.secondaryText.color)
            .padding(10)
            .background(palette.codeBackground.color, in: RoundedRectangle(cornerRadius: 6))
    }

    private func resolveLocalURL() -> URL? {
        if source.hasPrefix("/") {
            return URL(fileURLWithPath: source)
        }
        return reader.baseDirectory?.appendingPathComponent(source)
    }
}
