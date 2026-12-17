# Soda Backlog

Ideas saved for future iterations, focused on Soda as a native macOS sidecar for reviewing agent-written Markdown.

## Agentic Review & Live Workflow
- [ ] **Inline annotations & comments** — Click any block to attach a review comment (stored either as inline `<!-- @comment: ... -->` or in a sidecar file), with a one-click **"Copy feedback for agent"** button.
- [ ] **Live change indicator & auto-follow** — Subtle pulse or highlight on blocks modified during a live reload, plus an optional auto-scroll-to-bottom mode while an agent streams into a document.
- [ ] **Raw / diff toggle** — Quick `⌘E` peek at raw Markdown or diff against the previous reload snapshot.

## Markdown Features
- [ ] **YAML frontmatter card** — Parse leading `---` metadata blocks into a clean, collapsible header strip instead of plain text.
- [ ] **GitHub / Obsidian callouts** — Native tinted boxes with SF Symbols for `> [!NOTE]`, `> [!TIP]`, `> [!IMPORTANT]`, `> [!WARNING]`, and `> [!CAUTION]`.
- [ ] **Collapsible `<details>` / `<summary>`** — Native `DisclosureGroup` rendering for agent logs and verbose sections.
- [ ] **Footnotes (`[^1]`)** — Clickable footnote references and jumps.
- [ ] **LaTeX math (`$...$`, `$$...$$`)** — On-demand offline KaTeX rendering (reusing the same lightweight WebKit pattern as Mermaid).

## Export & Packaging
- [ ] **Export** — PDF / HTML / rich-text copy.
- [ ] **Custom app icon** — Native macOS 27 layered icon.
- [ ] **Code signing & `/usr/local/bin/soda` CLI** — Signed bundle and quick CLI launcher.
