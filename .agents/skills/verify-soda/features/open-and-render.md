# Open and render a Markdown fixture

A user can launch `Soda.app` with a Markdown file containing headings, checkboxes, a table, Swift/diff code blocks, and a Mermaid diagram without errors.

## Entry points

- Launch `"$REPO/dist/Soda.app/Contents/MacOS/Soda" "$RUN_DIR/sample.md"` (or Finder "Open With").

## Journey and proof

Prerequisite: **Doctor** has passed (`SODA_PID` running, `mermaid.min.js` bundled, `$RUN_DIR/sample.md` present).

1. Run `SodaCore` parser/highlighter unit tests (covered by `swift test` in `SKILL.md`). Expect exit code `0`.
2. Check the live window title for `SODA_PID` via System Events (requires Accessibility permission):
   ```bash
   osascript -e "tell application \"System Events\" to tell (first process whose unix id is $SODA_PID) to get name of window 1" \
     >"$EVIDENCE_DIR/window-title.txt" 2>"$EVIDENCE_DIR/window-title.err" || true
   ```
   Expect `sample.md`.
3. Capture a window screenshot into `$EVIDENCE_DIR/soda-window.png` using the snippet in `SKILL.md` (requires Screen Recording + Accessibility permissions).
4. Inspect `soda-window.png` (or confirm via visual review) that the heading, checkboxes, bordered table, highlighted Swift/diff blocks, and rendered Mermaid flowchart are visible.
5. Record whether Accessibility / Screen Recording were granted; if denied, keep `window-title.err` / `screencapture.err` and report the GUI check as unverified.

## Gotchas

- `Soda.app` must be launched from the `.app` bundle path (not a standalone binary in `.build/`) so `Bundle.main.resourceURL` resolves `mermaid.min.js`.
