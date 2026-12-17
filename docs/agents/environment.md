# Environment & Build Gotchas

Unwritten constraints that repository configs alone do not explain.

- **Generated Xcode project:** `Soda.xcodeproj` is gitignored and generated from `project.yml` via `xcodegen generate`. Edit `project.yml`, never the `.xcodeproj` directly.
- **Dual build & Sparkle pin:** `Package.swift` declares `Sparkle` solely so `Package.resolved` pins it for `-disableAutomaticPackageResolution`; `project.yml` links `Sparkle` only to the macOS `Soda` target (not `SodaCore`, `SodaUI`, `SodaQuickLook`, or `SodaMobile`). The `dependency 'sparkle' is not used by any target` warning is expected.
- **Headless DMG creation:** `osascript` targeting Finder blocks on TCC Automation prompts over SSH/headless shells. `scripts/release.sh` builds the styled DMG headlessly via `uvx --from 'dmgbuild[badge_icons]' dmgbuild`.
- **Signing & Sparkle keys:** `.env` (gitignored) stores `SODA_SIGN_IDENTITY` as a 40-char ASCII SHA-1 fingerprint (avoids UTF-8/MacRoman `é` mismatch in `codesign`). The Sparkle EdDSA private key lives in Keychain under `--account soda`.
- **Pre-release appcast:** Keep `site/appcast.xml` uncommitted until tagging and publishing the matching GitHub Release.
- **Local CI & hooks:** CI is intentionally local-only. Git hooks live in `.githooks/` (`core.hooksPath = .githooks`): `pre-commit` runs `gitleaks`, `pre-push` runs `scripts/check.sh`.
- **Xcode MCP:** `xcode` (`xcrun mcpbridge`) is configured globally in `~/.gemini/config/mcp_config.json` and hot-reloads in `agy`. Check the live `<mcp_servers>` list before assuming it is unavailable; call `XcodeOpenWorkspace` first if Xcode requests approval. Prefer `BuildProject` during iteration instead of verbose `xcodebuild`.
