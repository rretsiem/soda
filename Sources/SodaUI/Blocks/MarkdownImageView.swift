import AppKit
import SodaCore
import SwiftUI

struct MarkdownImageView: View {
    let source: String
    let alt: String

    @Environment(\.reader) private var reader

    private var palette: ThemePalette { reader.palette }

    var body: some View {
        Group {
            if let remoteURL = URL(string: source),
               let scheme = remoteURL.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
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
            } else if let localURL = resolveLocalURL(),
                      let nsImage = NSImage(contentsOf: localURL) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .accessibilityLabel(alt.isEmpty ? source : alt)
            } else {
                imageFallback
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
