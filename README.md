# Soda

A native macOS Markdown sidecar for watching and reviewing agent-written `.md` files.

Built with SwiftUI, AppKit, and `swift-markdown`. Inspired by ColaMD, without Electron—Soda renders documents natively and loads an on-demand system WebKit view only when a page contains a Mermaid diagram.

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

## Roadmap & Verification

Planned work lives in [BACKLOG.md](BACKLOG.md).

There is no hosted CI workflow; builds and `swift test` are run locally.

## License

MIT. See [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
