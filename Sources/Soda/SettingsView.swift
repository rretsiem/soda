import SwiftUI

struct AppearancePopoverView: View {
    @AppStorage("soda.appearance") private var appearanceRaw: String = SodaAppearance.system.rawValue
    @AppStorage("soda.theme") private var themeRaw: String = SodaTheme.default.rawValue
    @AppStorage("soda.fontStyle") private var fontStyleRaw: String = SodaFontStyle.sans.rawValue
    @AppStorage("soda.fontScale") private var fontScale: Double = 1.0

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Appearance")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Picker("Appearance", selection: $appearanceRaw) {
                    ForEach(SodaAppearance.allCases) { mode in
                        Label(mode.label, systemImage: mode.systemImage)
                            .tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Theme")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(SodaTheme.allCases) { theme in
                        ThemeSwatchButton(
                            theme: theme,
                            palette: theme.palette(for: effectiveScheme),
                            isSelected: themeRaw == theme.rawValue
                        ) {
                            themeRaw = theme.rawValue
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Typography")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((fontScale * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Picker("Font", selection: $fontStyleRaw) {
                        ForEach(SodaFontStyle.allCases) { style in
                            Text(style.label).tag(style.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 110)

                    Slider(value: $fontScale, in: 0.7...1.8, step: 0.05)
                }
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private var effectiveScheme: ColorScheme {
        SodaAppearance(rawValue: appearanceRaw)?.colorScheme ?? colorScheme
    }
}

private struct ThemeSwatchButton: View {
    let theme: SodaTheme
    let palette: ThemePalette
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(palette.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(isSelected ? Color.accentColor : palette.border, lineWidth: isSelected ? 2 : 1)
                        )
                    HStack(spacing: 3) {
                        Text("Aa")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.text)
                        Circle()
                            .fill(palette.accent)
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(height: 34)

                Text(theme.label)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }
}

struct SettingsView: View {
    var body: some View {
        AppearancePopoverView()
            .frame(width: 340)
            .padding(8)
    }
}
