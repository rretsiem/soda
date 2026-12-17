# Soda Backlog

Ideas saved for post-v1.0 iterations.

## Agentic Review & Workflow
- [ ] **Raw / diff peek toggle (`⌘E`)** — Quick peek at raw Markdown or diff against the previous reload snapshot.
- [ ] **Subtle Metal shaders** — Optional procedural Paper/Sepia grain texture and 120 Hz live-change shimmer sweep (respecting Reduce Motion and Reduce Transparency, 0 idle GPU drain).

## Markdown Features
- [ ] **Collapsible `<details>` / `<summary>`** — Native `DisclosureGroup` rendering for verbose agent logs and sections.
- [ ] **Footnotes (`[^1]`)** — Clickable footnote references and jumps (completing OKF v0.3's optional GFM footnote spec).
- [ ] **LaTeX math (`$...$`, `$$...$$`)** — On-demand offline KaTeX rendering reusing the shared offscreen WebKit pool.

## Export & Distribution
- [ ] **Export** — PDF / HTML / rich-text copy.
- [ ] **Homebrew cask** — `brew install --cask soda` after the first notarized GitHub Release.
- [ ] **Sparkle auto-updater** — In-app update checks via `appcast.xml` hosted on `soda.stratinator.com`.
