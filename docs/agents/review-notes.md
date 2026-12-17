# Review Notes (Judgement Rules)

Mechanical checks live in `scripts/check.sh`. Check these judgement-level rules during code review:

- **SwiftUI `body` purity & invalidation:** Keep synchronous disk I/O, system availability queries (e.g. `SystemLanguageModel.default.availability`), and font/formatter allocation out of `body`. Keep `@Environment` value types `Equatable` so unrelated parent updates (scroll, hover, find) do not invalidate every visible block.
- **Stale-snapshot write-back:** Before mutating or deleting a user-editable file slice by line range, verify the target slice still matches the entity being edited; abort and surface an error if it shifted on disk.
- **Universal `SodaCore` & `SodaUI`:** Both targets compile for macOS 26 and iOS/iPadOS 26. Keep `SodaCore` free of `AppKit`/`UIKit` imports, and isolate `SodaUI` platform differences in `Sources/SodaUI/Platform.swift` (or narrow `#if canImport(...)` blocks when a type cannot be aliased cleanly).
