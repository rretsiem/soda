---
name: verify-soda
description: >
  Verify Soda (the native macOS Markdown viewer in dist/Soda.app) through its
  real app bundle launch, core unit tests, and user-facing reading journeys
  (rendering, live reload, checkboxes, and themes). Use after changing SodaCore
  or Soda UI, before releasing, or when a user asks to verify Soda.
---

# Verify Soda

Verify the real macOS `dist/Soda.app` bundle and `SodaCore` contracts using a run-owned scratch directory and a separate evidence directory. Never kill or alter another Soda window or user Markdown file.

## Prerequisites

- macOS 26+ with Swift toolchain installed (`swift --version`).
- Repo root exported as `REPO="$(git rev-parse --show-toplevel)"` (run from inside your clone).
- **For GUI window checks and screenshots:** an **unlocked desktop GUI session** (not a locked/loginwindow or headless session) and macOS **Screen Recording** permission (for `screencapture`). Record any missing session/permission as an unverified condition rather than skipping the step silently.

## Setup (run-owned paths)

Allocate a disposable scratch directory for fixtures and a **separate** evidence directory outside disposable state so cleanup never deletes proof:

```bash
REPO="${REPO:-$(git rev-parse --show-toplevel)}"
RUN_ID="soda-verify-$(date +%Y%m%d-%H%M%S)-$$"
RUN_DIR="$(mktemp -d "/tmp/${RUN_ID}.XXXXXX")"
EVIDENCE_DIR="/tmp/${RUN_ID}-evidence"
mkdir -p "$EVIDENCE_DIR"
```

Reuse `REPO`, `RUN_DIR`, `EVIDENCE_DIR`, and `SODA_PID` across every command in this run.

## Build and fixture

Build the release `.app` bundle (if missing or after code changes) and write a representative fixture file into `RUN_DIR`:

```bash
cd "$REPO" && ./scripts/bundle.sh >"$EVIDENCE_DIR/bundle.log" 2>&1
```

Create `$RUN_DIR/sample.md`:

````bash
cat >"$RUN_DIR/sample.md" <<'EOF'
# Soda Verification Fixture

- [ ] Toggle this task
- [x] Already done

| Engine | Native |
| :--- | :---: |
| Soda | Yes |

```swift
let app = "Soda" // fast
```

```diff
-old line
+new line
```

```mermaid
flowchart LR
  Agent --> Markdown --> Soda
```
EOF
````

## Launch

Start `Soda.app` via `open -a` (registers properly with LaunchServices and macOS 26/27 WindowServer so the window renders and appears in `CGWindowListCopyWindowInfo`) and capture the newest `Soda` PID:

```bash
open -a "$REPO/dist/Soda.app" "$RUN_DIR/sample.md"
sleep 2.5
SODA_PID="$(pgrep -x Soda -n || true)"
```

Readiness signal: `SODA_PID` is alive (`kill -0 "$SODA_PID"`) and `CGWindowListCopyWindowInfo` reports a layer-0 window for `SODA_PID` whose title contains `sample.md`.

## Doctor (read-only)

Run before the first journey, on each fresh session, and after any unexpected failure. This command changes nothing:

```bash
echo "=== Doctor ===" | tee "$EVIDENCE_DIR/doctor.log"
test -x "$REPO/dist/Soda.app/Contents/MacOS/Soda" && echo "OK: binary executable" | tee -a "$EVIDENCE_DIR/doctor.log"
test -f "$REPO/dist/Soda.app/Contents/Resources/Soda_SodaUI.bundle/Contents/Resources/mermaid.min.js" && echo "OK: mermaid.min.js bundled" | tee -a "$EVIDENCE_DIR/doctor.log"
test -f "$RUN_DIR/sample.md" && echo "OK: fixture exists" | tee -a "$EVIDENCE_DIR/doctor.log"
kill -0 "$SODA_PID" 2>/dev/null && echo "OK: Soda PID $SODA_PID running" | tee -a "$EVIDENCE_DIR/doctor.log"
ls -t ~/Library/Logs/DiagnosticReports/Soda-*.ips 2>/dev/null | head -n 3 | tee -a "$EVIDENCE_DIR/doctor.log" || true
```

If `SODA_PID` is dead or wedged, run **Cleanup** for that PID and repeat **Launch**.

## Drive and evidence

1. Run `SodaCore` unit tests and save the log:
   ```bash
   cd "$REPO" && swift test >"$EVIDENCE_DIR/swift-test.log" 2>&1; echo "EXIT=$?" >>"$EVIDENCE_DIR/swift-test.log"
   ```
2. Pick one or more mapped journeys in [features/README.md](features/README.md) and execute every step.
3. Window screenshot capture (uses `CGWindowListCopyWindowInfo` — no Accessibility permission required; requires Screen Recording permission):
   ```bash
   WIN_ID="$(swift -e "import CoreGraphics; import Foundation; let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []; let matches = list.filter { (\$0[kCGWindowOwnerPID as String] as? Int) == $SODA_PID && (\$0[kCGWindowLayer as String] as? Int) == 0 && (\$0[kCGWindowIsOnscreen as String] as? Int) == 1 && ((\$0[kCGWindowBounds as String] as? [String: Double])?[\"Width\"] ?? 0) > 400 && ((\$0[kCGWindowBounds as String] as? [String: Double])?[\"Height\"] ?? 0) > 300 }; if let w = matches.first(where: { (\$0[kCGWindowName as String] as? String ?? \"\").contains(\"sample\") }) ?? matches.first { print(w[kCGWindowNumber as String] ?? \"\") }")"
   if [ -n "$WIN_ID" ]; then
     screencapture -l "$WIN_ID" -o -x "$EVIDENCE_DIR/soda-window.png" 2>"$EVIDENCE_DIR/screencapture.err" || true
   fi
   ```
   If `WIN_ID` is empty or `screencapture` fails, keep the `.err` file as evidence and report the missing macOS permission.

## Cleanup

Tear down **only** `SODA_PID` and `RUN_DIR` (even after a failed run). Never run `pkill Soda` or remove `EVIDENCE_DIR`:

```bash
if [ -n "${SODA_PID:-}" ] && kill -0 "$SODA_PID" 2>/dev/null; then
  kill "$SODA_PID"
  sleep 0.5
  kill -0 "$SODA_PID" 2>/dev/null && kill -9 "$SODA_PID" || true
fi
rm -rf "$RUN_DIR"
```

Confirm after teardown:
- `kill -0 "$SODA_PID" 2>/dev/null` fails (process gone).
- `test ! -e "$RUN_DIR"` succeeds (disposable fixture removed).
- `ls -la "$EVIDENCE_DIR"` shows preserved logs/screenshots.
