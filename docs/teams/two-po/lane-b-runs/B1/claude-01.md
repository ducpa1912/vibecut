# B1 loudness · Claude 01

2026-12-12 · Claude (lane B lead), cloud Linux worktree of `ducpa1912/vibecut`. Founder's word: "Start B1".

## Where

- Branch `lb/b1-loudness` from `ducksuite` `e7f01d9` (B0 integrated). Candidate `ece4f2f`.
- Reservation recorded in operations.md (`3bd49ff` on `ducksuite`).
- Not merged. VibeCut `main` untouched.

## Decisions on lead-scope-01's open questions

- Q1 report surface: no new queue columns. The loudness result goes into the render's `.fill.json` summary and the completion message the Render screen already shows ("Render complete · Loudness −21.3 → −14.0 LUFS"). Smallest change that shows the plan's line.
- Q2 cancel: checked before pass 1 and before pass 2. A running pass finishes, as with every other `_run` step; the temp file is removed and the output stays intact.
- Q3 after value: pass 2's own `output_i`, which loudnorm measures on the stream it writes. Tests re-measure the file independently.
- Placement: after the leftover check, not right after `_mix_sfx_audio`. A refill throws its first pass away before reaching it, and pass 2 copies the picture, so the check still describes the file.
- A cut save that does not send `loudness` keeps the stored target, so a client that does not know the field cannot drop it.

## Files changed

`duckcore/render.py` (`_run_output`, `_apply_loudness`, completion message, call in `render_edit`), `duckcore/edits.py` (`LOUDNESS_TARGETS`, `set_cut`), `duckcore/main.py` (`CutBody.loudness`), `static/duck/app.js` (Render loudness select and its change handler), `tests/test_loudness.py` (new, 28 cases).

## Checks actually run (Linux, ffmpeg 6.1.1, generated sine and silence only)

| Command | Result |
|---|---|
| `pytest -q tests/test_loudness.py` before the code | 23 failed |
| `pytest -q tests/test_loudness.py` after | 28 passed, none skipped |
| `pytest -q` full suite | 520 passed, 5 skipped, 3 failed (macOS fonts, same on `ducksuite`) |
| `find static -name '*.js' \| xargs -n1 node --check` | OK |
| `git diff --check` | clean |
| 60 s −30 dBFS tone at −14 | −51.1 → −14.1 LUFS, peak −10.5 dBTP, 4.2 s for both passes (0.07× audio length) |

Unit acceptance from the plan: the tone lands within ±0.5 LU at −14, −16 and −23; Off leaves the file byte-identical; true peak ≤ −1.0 dBTP; output stays 48 kHz.

## Deferred, Mac only

1. Live: render a founder clip at −14 and measure with `ffmpeg -af ebur128`. Pass: within ±0.5 LU.
2. Perf: the same edit with the target on and off. Fails if loudness adds more than 1.2× the audio length.
3. Full suite on the Mac's ffmpeg 9.0.2 (the cloud has 6.1.1).
4. Founder review of the new Render control and the completion line.
5. Independent tester pass on `ece4f2f`, since Claude wrote it.

Known limit, unchanged: the mixes sum with `normalize=0` and no limiter, so a mix that already clips before loudnorm stays clipped; the −1 dBTP ceiling only applies from here on.

## Next owner

Founder or an independent tester for the deferred items. Claude integrates on the founder's word.
