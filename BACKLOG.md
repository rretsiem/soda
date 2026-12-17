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
- [ ] **Mac App Store & iOS App Store readiness** — Prep required before submitting to either store (shares `NSFileCoordinator`/`NSFilePresenter` + security-scoped bookmarks with the iPadOS/iOS app above):
  - **Dual macOS target (MAS):** Add a `SodaMAS` target/config in `project.yml` without `Sparkle.framework` or `SU*` keys in `Info.plist` (guard `Updater.swift` / menu with `#if canImport(Sparkle)`).
  - **App Sandbox entitlements (MAS):** Add `App/SodaMAS.entitlements` with `com.apple.security.app-sandbox`, `files.user-selected.read-write`, `files.bookmarks.app-scope`, and `network.client` (for `AsyncImage`).
  - **Sandbox-safe file access (MAS & iOS):** Switch atomic writes (`FileWriteQueue`) and live reload (`FileWatcher` parent-dir `O_EVTONLY` gets `EPERM` on single-file grants) to `NSFileCoordinator` + `NSFilePresenter`. Replace plain path strings in `recentFiles` / *Restore last file* with security-scoped bookmarks (`withSecurityScope` on macOS, `minimalBookmark` on iOS). Handle sibling images, relative links, `[[wikilinks]]`, and sidebar listing with a clear prompt when only a single file is granted.
  - **Remove private `WKWebView` KVC:** Replace `view.setValue(false, forKey: "drawsBackground")` in `MermaidView.swift` with public `underPageBackgroundColor = .clear` (macOS) / `isOpaque = false` + `backgroundColor = .clear` (iOS); verify transparent snapshots in Light & Dark Mode.
  - **Privacy manifest & `Info.plist`:** Add `PrivacyInfo.xcprivacy` declaring Required Reason APIs `CA92.1` (`UserDefaults`) and `C617.1` (`stat()` / `.contentModificationDateKey`). Add `LSApplicationCategoryType` (`developer-tools` or `productivity`) and `ITSAppUsesNonExemptEncryption = false`. Change `CFBundleTypeRole` from `Viewer` to `Editor` (checkbox/comment write-back) and consider dropping `public.plain-text`.
  - **Packaging & App Store Connect:** Sign MAS as `.pkg` (`productbuild` + *Apple Distribution* & *3rd Party Mac Developer Installer* certs) with incrementing `CFBundleVersion`, and publish a Privacy Policy / Support URL on `soda.stratinator.com`.
- [ ] **Export** — PDF / HTML / rich-text copy.
- [ ] **Homebrew cask** — `brew install --cask soda` after the first notarized GitHub Release.
