import SodaCore
import SodaUI
import SwiftUI

struct AppearancePane: View {
    @AppStorage(AppSettings.fontScale) private var fontScale: Double = FontScale.defaultValue
    @AppStorage(AppSettings.bodyFont) private var bodyFont: String = AppSettings.defaultBodyFont
    @AppStorage(AppSettings.monoFont) private var monoFont: String = AppSettings.defaultMonoFont
    @AppStorage(AppSettings.codeLigatures) private var codeLigatures: Bool = AppSettings.defaultCodeLigatures
    @AppStorage(AppSettings.readingWidth) private var readingWidthRaw: String = AppSettings.defaultReadingWidth.rawValue

    private var bodyFontSelection: Binding<String> {
        Binding(
            get: { Typography.resolvedBodyFont(bodyFont) },
            set: { bodyFont = $0 }
        )
    }

    private var monoFontSelection: Binding<String> {
        Binding(
            get: { Typography.resolvedMonoFont(monoFont) },
            set: { monoFont = $0 }
        )
    }

    var body: some View {
        Form {
            Section("Appearance") {
                AppearanceModePicker()
            }

            Section("Theme") {
                ThemeSwatchGrid()
            }

            Section {
                TypographyControls()
                Picker("Body Font", selection: bodyFontSelection) {
                    ForEach(Typography.availableBodyFonts(), id: \.self) { font in
                        Text(font).tag(font)
                    }
                }
                Picker("Monospace Font", selection: monoFontSelection) {
                    ForEach(Typography.availableMonoFonts(), id: \.self) { font in
                        Text(font).tag(font)
                    }
                }
                Toggle("Code ligatures", isOn: $codeLigatures)
            } header: {
                HStack {
                    Text("Typography")
                    Spacer()
                    Text("\(Int((fontScale * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Section("Reading Width") {
                Picker("Reading Width", selection: $readingWidthRaw) {
                    ForEach(ReadingWidth.allCases) { width in
                        Text(width.label).tag(width.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .formStyle(.grouped)
    }
}

struct AppearancePopoverView: View {
    @AppStorage(AppSettings.fontScale) private var fontScale: Double = FontScale.defaultValue

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Appearance")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                AppearanceModePicker()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Theme")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ThemeSwatchGrid()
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
                TypographyControls()
            }
        }
        .padding(16)
        .frame(width: 280)
    }
}

private struct AppearanceModePicker: View {
    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue

    var body: some View {
        Picker("Appearance", selection: $appearanceRaw) {
            ForEach(SodaAppearance.allCases) { mode in
                Label(mode.label, systemImage: mode.systemImage)
                    .tag(mode.rawValue)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

private struct ThemeSwatchGrid: View {
    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue
    @AppStorage(AppSettings.theme) private var themeRaw: String = AppSettings.defaultTheme.rawValue
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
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

    private var effectiveScheme: SchemeKind {
        SodaAppearance(rawValue: appearanceRaw)?.schemeKind ?? SchemeKind(colorScheme)
    }
}

private struct TypographyControls: View {
    @AppStorage(AppSettings.fontStyle) private var fontStyleRaw: String = AppSettings.defaultFontStyle.rawValue
    @AppStorage(AppSettings.fontScale) private var fontScale: Double = FontScale.defaultValue

    var body: some View {
        HStack(spacing: 10) {
            Picker("Font", selection: $fontStyleRaw) {
                ForEach(SodaFontStyle.allCases) { style in
                    Text(style.label).tag(style.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 110)

            Slider(value: $fontScale, in: FontScale.range, step: FontScale.step)
        }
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
                        .fill(palette.background.color)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(isSelected ? Color.accentColor : palette.border.color, lineWidth: isSelected ? 2 : 1)
                        )
                    HStack(spacing: 3) {
                        Text("Aa")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.text.color)
                        Circle()
                            .fill(palette.accent.color)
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
