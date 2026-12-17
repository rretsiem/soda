# Soda

A fast, native macOS Markdown viewer built with SwiftUI, AppKit, and `swift-markdown`. Zero Electron; an on-demand system WebKit view is loaded only when rendering Mermaid diagrams.

## Features

- [x] Distraction-free reading view with native macOS tabs (`⌘T`)
- [x] Live reload on disk changes — including atomic saves from Claude Code, Codex, or vim
- [x] Clickable task checkboxes that write straight back to the `.md` file
- [x] Collapsible folder sidebar (`⌘\`) and document outline (`⌘⇧O`)
- [x] System / Light / Dark appearance + 6 adaptive themes (Default, Paper, Sepia, Nord, Solarized, Gruvbox) (`⌘1`–`⌘6`, `⌘,`)
- [x] In-document find (`⌘F`), font zoom (`⌘+` / `⌘-` / `⌘0`), drag & drop, and code-block copy
- [x] Offline Mermaid diagram rendering (with source toggle & copy)
- [x] Syntax highlighting for common languages + `diff` line tinting
- [x] Clean GFM tables with column borders, wrapping, and copy-as-Markdown

## Usage

```bash
# Run tests
swift test

# Build release Soda.app bundle
./scripts/bundle.sh

# Open a file or folder
open -a dist/Soda.app README.md
```

## Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘O` | Open file or folder |
| `⌘T` | New native tab |
| `⌘\` | Toggle file sidebar |
| `⌘⇧O` | Toggle heading outline |
| `⌘F` | Find in document |
| `⌘1`–`⌘4` | Switch theme |
| `⌘+` / `⌘-` / `⌘0` | Zoom in / out / reset |
