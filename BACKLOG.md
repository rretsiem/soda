# Soda Backlog

Ideas saved for post-v1.0 iterations.

## Agentic Review & Workflow
- [ ] **Raw / diff peek toggle (`⌘E`)** — Quick peek at raw Markdown or diff against the previous reload snapshot.
- [ ] **Subtle Metal shaders** — Optional procedural Paper/Sepia grain texture and 120 Hz live-change shimmer sweep (respecting Reduce Motion and Reduce Transparency, 0 idle GPU drain).

## Markdown Features
- [ ] **Collapsible `<details>` / `<summary>`** — Native `DisclosureGroup` rendering for verbose agent logs and sections.
- [ ] **Footnotes (`[^1]`)** — Clickable footnote references and jumps (completing OKF v0.3's optional GFM footnote spec).
- [ ] **LaTeX math (`$...$`, `$$...$$`)** — On-demand offline KaTeX rendering reusing the shared offscreen WebKit pool.

## Platforms
- [ ] **iPadOS & iOS 26 app (universal)** — Reuse `SodaCore` (0 `AppKit` imports) and add `.iOS(.v26)` + `UIKit` shims in the 4 `AppKit` files of `SodaUI` (`Typography`, `MarkdownImageView`, `MermaidView`, `HoverCopyButton`). Thin `SodaMobile` target in `project.yml` (`TARGETED_DEVICE_FAMILY: "1,2"`, `AppIcon.icon`, no Sparkle):
  - **Files.app & live sync:** `LSSupportsOpeningDocumentsInPlace`, `CFBundleDocumentTypes` (`net.daringfireball.markdown`, `public.markdown`, `net.ia.markdown`, role `Editor`), `UTImportedTypeDeclarations`, security-scoped bookmarks for recents/pinned folders, and `NSFileCoordinator` + `NSFilePresenter` (instead of `O_EVTONLY`) for iCloud Drive / Working Copy / Obsidian vaults. Note: handle sibling images/wikilinks gracefully when only a single file (not its parent folder) is granted.
  - **Adaptive UI:** `NavigationSplitView` + Stage Manager + keyboard shortcuts + popover comments on iPad; `NavigationStack` + `.medium` comment sheets + subtle tappable copy buttons on iPhone.
  - **System integration & distribution:** Shared App Intents (`OpenInSodaIntent` with `IntentFile`, `SwitchThemeIntent`, `SwitchAppearanceIntent`, optional `AddReviewCommentIntent`), iOS `SodaQuickLook` extension (plus optional Share/Action extension), and TestFlight / App Store release (reusing `com.stratinator.soda`). Note: iOS/iPadOS has no global Settings default-Markdown toggle; rely on Files.app *Open With* / *Always Open With* and Quick Look.

## Export & Distribution
- [ ] **Export** — PDF / HTML / rich-text copy.
- [ ] **Homebrew cask** — `brew install --cask soda` after the first notarized GitHub Release.
