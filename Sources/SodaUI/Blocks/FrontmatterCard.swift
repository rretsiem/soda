import SodaCore
import SwiftUI

public struct FrontmatterCard: View {
    let frontmatter: Frontmatter

    @Environment(\.reader) private var reader
    @State private var isExpanded = false
    @State private var okf: OKFMetadata?

    public init(frontmatter: Frontmatter) {
        self.frontmatter = frontmatter
        _okf = State(initialValue: OKFMetadata.parse(from: frontmatter))
    }

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    private var titleValue: String? {
        let value = frontmatter.fields.first { $0.key.lowercased() == "title" }?.value
        return (value?.isEmpty == false) ? value : nil
    }

    private var fieldCountLabel: String {
        let count = frontmatter.fields.count
        return count == 1 ? "1 field" : "\(count) fields"
    }

    private static let linkAllowedCharacters = CharacterSet.urlPathAllowed.union(CharacterSet(charactersIn: "#?"))

    public var body: some View {
        Group {
            if let okf, let supersededBy = okf.supersededBy {
                VStack(alignment: .leading, spacing: 8) {
                    supersededBanner(target: supersededBy)
                    card(okf: okf)
                }
            } else {
                card(okf: okf)
            }
        }
        .onChange(of: frontmatter) { _, updated in
            okf = OKFMetadata.parse(from: updated)
        }
    }

    private func card(okf: OKFMetadata?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(reader.typography.metadataChevronFont(scale: fontScale))
                        .foregroundStyle(palette.secondaryText.color)
                        .frame(width: 12)
                    Text(titleValue ?? fieldCountLabel)
                        .font(reader.typography.metadataFont(scale: fontScale, weight: titleValue == nil ? .regular : .medium))
                        .foregroundStyle(titleValue == nil ? palette.secondaryText.color : palette.text.color)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let okf {
                        okfBadges(for: okf)
                    }
                    Spacer(minLength: 8)
                    if titleValue != nil {
                        Text(fieldCountLabel)
                            .font(reader.typography.metadataCaptionFont(scale: fontScale))
                            .foregroundStyle(palette.secondaryText.color)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Document metadata, \(fieldCountLabel)")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                Rectangle()
                    .fill(palette.border.color)
                    .frame(height: 1)

                Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 6) {
                    ForEach(Array(frontmatter.fields.enumerated()), id: \.offset) { _, field in
                        GridRow {
                            Text(field.key)
                                .font(reader.typography.metadataFont(scale: fontScale, weight: .medium))
                                .foregroundStyle(palette.secondaryText.color)
                            Text(field.value)
                                .font(reader.typography.metadataFont(scale: fontScale))
                                .foregroundStyle(palette.text.color)
                                .fixedSize(horizontal: false, vertical: true)
                                .gridColumnAlignment(.leading)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(palette.codeBackground.color)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(palette.border.color, lineWidth: 1)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private func okfBadges(for okf: OKFMetadata) -> some View {
        if let type = okf.type {
            pill(type, icon: nil, kind: typeKind(type))
        }
        switch okf.trustStatus {
        case .verified:
            pill("Verified", icon: "checkmark.seal.fill", kind: .tip)
        case .staleVerification:
            pill("Stale verification", icon: "exclamationmark.triangle.fill", kind: .warning)
        case .generated:
            pill("Generated", icon: "sparkles", kind: .note)
        case .unknown:
            EmptyView()
        }
        if okf.isStale() {
            pill("Stale", icon: "clock.badge.exclamationmark", kind: .caution)
        }
    }

    private func typeKind(_ type: String) -> CalloutKind? {
        switch type.lowercased() {
        case "concept", "reference": .note
        case "howto": .tip
        case "decision": .important
        case "metric": .warning
        default: nil
        }
    }

    private func pill(_ label: String, icon: String?, kind: CalloutKind?) -> some View {
        let colors = kind.map { CalloutPalette.colors(for: $0, scheme: reader.scheme) }
        let foreground = colors?.title.color ?? palette.secondaryText.color
        let background = colors.map {
            RGBA(r: $0.rail.r, g: $0.rail.g, b: $0.rail.b, a: $0.tintAlpha)
                .composited(over: palette.codeBackground).color
        } ?? palette.background.color

        return HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(reader.typography.metadataChevronFont(scale: fontScale))
                    .accessibilityHidden(true)
            }
            Text(label)
                .font(reader.typography.metadataCaptionFont(scale: fontScale))
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(background, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.border.color, lineWidth: colors == nil ? 1 : 0))
    }

    private func supersededBanner(target: String) -> some View {
        let colors = CalloutPalette.colors(for: .warning, scheme: reader.scheme)
        let tint = RGBA(r: colors.rail.r, g: colors.rail.g, b: colors.rail.b, a: colors.tintAlpha)
            .composited(over: palette.background)
        let destination = URL(string: target)
            ?? target.addingPercentEncoding(withAllowedCharacters: Self.linkAllowedCharacters)
                .flatMap(URL.init(string:))

        return HStack(spacing: 6) {
            Image(systemName: "arrow.triangle.branch")
                .font(reader.typography.metadataChevronFont(scale: fontScale))
                .foregroundStyle(colors.title.color)
                .accessibilityHidden(true)
            Text("Superseded by")
                .font(reader.typography.metadataFont(scale: fontScale, weight: .medium))
                .foregroundStyle(colors.title.color)
            if let destination {
                Link(target, destination: destination)
                    .font(reader.typography.metadataFont(scale: fontScale))
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(target)
                    .font(reader.typography.metadataFont(scale: fontScale))
                    .foregroundStyle(palette.text.color)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(tint.color, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(colors.rail.color.opacity(0.35), lineWidth: 1))
    }
}
