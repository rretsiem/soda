# Soda

A native macOS Markdown sidecar for watching and reviewing agent-written `.md` files.

Built with SwiftUI, AppKit, and `swift-markdown`. Inspired by ColaMD, without Electron—Soda renders documents natively and loads an on-demand system WebKit view only when a page contains a Mermaid diagram.

<p align="center">
  <img src="docs/images/soda-light.png" alt="Soda in Light Mode" width="49%">
  <img src="docs/images/soda-dark.png" alt="Soda in Dark Mode" width="49%">
</p>

## Requirements

- macOS 26 (Tahoe) or later
- Swift 6 / Xcode (for building from source)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) for building the `.app` bundle (`brew install xcodegen`)

## Features

- Live reload on disk changes, including atomic saves from tools like Claude Code, Codex, and vim
- Clickable task checkboxes that write straight back to the `.md` file
- Offline Mermaid diagram rendering, with source toggle and copy
- Syntax highlighting for common languages plus `diff` line tinting and code-block copy
- GFM tables with column borders, wrapping, and copy-as-Markdown
- System, Light, and Dark appearance with 6 adaptive themes (Default, Paper, Sepia, Nord, Solarized, Gruvbox)
- Sans and Serif typography with adjustable zoom
- Collapsible folder sidebar and document outline inspector
- Native macOS tabs
- In-document find
- Drag and drop for files and folders

## Quick Start

```bash
# Build the release Soda.app bundle
./scripts/bundle.sh

# Open a file or folder
open -a dist/Soda.app README.md

# Run tests
swift test
```

## CLI

```bash
# Install the launcher onto your PATH (from the repo root)
ln -sf "$PWD/scripts/soda" /usr/local/bin/soda

# Open a file, a folder, or launch Soda
soda README.md
soda .
soda
```

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘O` | Open file or folder |
| `⌘N` | New window |
| `⌘T` | New tab |
| `⌘\` | Toggle folder sidebar |
| `⌘⇧O` | Toggle outline inspector |
| `⌘F` | Find in document |
| `⌘,` | Open Settings |
| `⌘1`–`⌘6` | Switch theme |
| `⌘+` / `⌘-` / `⌘0` | Zoom in / out / actual size |

## Release (Signing & Notarization)

`./scripts/bundle.sh` stays unsigned for local builds and needs no environment variables. To build a signed, notarized `dist/Soda.dmg` and `dist/Soda.dmg.sha256`, provide:

- `SODA_SIGN_IDENTITY`: name or SHA-1 of your Developer ID Application certificate.
- `SODA_NOTARY_PROFILE`: keychain profile created with `xcrun notarytool store-credentials`.
- `SODA_SPARKLE_PUBLIC_KEY` *(optional for local builds; required for auto-updates)*: public EdDSA key printed by Sparkle's `generate_keys --account soda` (the private key stays in your Keychain under account `soda`). When omitted, Sparkle stays disabled with no alerts.

Place them in `.env` or `.env.release` (both ignored by `.gitignore`) or export them in your shell, then run:

```bash
./scripts/release.sh
```

The script builds `dist/Soda.app`, signs extensions and the app inside-out with hardened runtime, verifies the signature, creates and signs `dist/Soda.dmg` with an `/Applications` symlink, submits it to `notarytool --wait`, staples the DMG, runs `spctl --assess` on both app and DMG, and writes `dist/Soda.dmg.sha256`. Only the DMG is stapled; the app inside is verified online on first launch.

Keep `.env.release`, signing identities, and `codesign -dv` output out of committed files.

## Roadmap & Verification

Planned work lives in [BACKLOG.md](BACKLOG.md).

There is no hosted CI workflow; builds and `swift test` are run locally.

## License

MIT. See [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
