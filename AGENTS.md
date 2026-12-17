# Soda

## Agent skills

### Issue tracker

GitHub Issues on `rretsiem/soda` via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default five canonical labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context (`GLOSSARY.md` and `docs/adr/` at repo root, created lazily). See `docs/agents/domain.md`.

## Pointers

- **Checks:** Run `./scripts/check.sh` (also runs on `pre-push`). Prefer Xcode MCP `BuildProject` over raw `xcodebuild` when iterating.
- **Verification:** Run `.agents/skills/verify-soda/SKILL.md` after changing `SodaCore`, `SodaUI`, `Soda`, or `scripts/bundle.sh`.
- **Environment:** See `docs/agents/environment.md` for `xcodegen`, Sparkle pinning, signing, DMG builds, and Xcode MCP gotchas.
- **Review:** See `docs/agents/review-notes.md` for SwiftUI/macOS judgement rules beyond `scripts/check.sh`.
