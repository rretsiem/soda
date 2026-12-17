# Task checkboxes and themes

Clicking a task checkbox writes the updated `[x]`/`[ ]` state atomically back to disk, and switching appearance/themes updates the reading canvas cleanly.

## Entry points

- Click a task checkbox in the rendered document.
- Open the titlebar `aA` Appearance popover, `View > Appearance` / `View > Theme` (`⌘1`–`⌘6`), or `Soda > Settings…` (`⌘,`).

## Journey and proof

Prerequisite: **Doctor** has passed and `SODA_PID` is viewing `$RUN_DIR/sample.md` with `- [ ] Toggle this task`.

1. Confirm `Toggles task checkboxes in place while preserving line endings and non-task lines` passed in `$EVIDENCE_DIR/swift-test.log`.
2. In the live window (or via Accessibility UI click on `Incomplete task` button when permitted), toggle the first checkbox and verify disk persistence:
   ```bash
   grep -n "Toggle this task" "$RUN_DIR/sample.md" >"$EVIDENCE_DIR/checkbox.log"
   ```
   Expect `- [x] Toggle this task`.
3. Switch theme via `View > Theme > Nord` (`⌘4`) and switch appearance between `Light` and `Dark` via `View > Appearance`. Confirm `SODA_PID` stays responsive and no error appears in `$EVIDENCE_DIR/stderr.log`.
4. Save a screenshot of the themed window when Screen Recording is available, or note manual/permission gaps in the report.

## Gotchas

- Never mutate a real user file; `$RUN_DIR/sample.md` is disposable and deleted during cleanup.
