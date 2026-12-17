# Live reload on atomic save

When an external agent or editor replaces a watched `.md` file via an atomic rename (temp file + `mv`), Soda reloads the new content without crashing or requiring a manual refresh.

## Entry points

- Write to `"$RUN_DIR/sample.md"` atomically while `SODA_PID` is open on it.

## Journey and proof

Prerequisite: **Doctor** has passed and `SODA_PID` is viewing `$RUN_DIR/sample.md`.

1. Perform an atomic save from a separate file:
   ```bash
   cat >"$RUN_DIR/sample.tmp" <<'EOF'
   # Soda Verification Fixture — Reloaded

   - [x] Toggle this task
   - [x] Already done
   EOF
   mv "$RUN_DIR/sample.tmp" "$RUN_DIR/sample.md"
   sleep 0.5
   ```
2. Confirm `SODA_PID` is still running and `stderr.log` remains empty:
   ```bash
   kill -0 "$SODA_PID" && echo "OK: alive after atomic reload" >"$EVIDENCE_DIR/live-reload.log"
   ```
3. Confirm the `FileWatcher detects atomic writes on disk` test passed in `$EVIDENCE_DIR/swift-test.log`.
4. (When Screen Recording is available) capture `$EVIDENCE_DIR/soda-reloaded.png` and verify the heading reads `Soda Verification Fixture — Reloaded`.

## Gotchas

- `FileWatcher` uses a 60 ms debounce; wait at least 0.5 s before checking or capturing the reloaded window.
