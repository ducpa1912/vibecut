# B3 constant clip speed · Claude 01

2026-12-12 · Claude (lane B lead), cloud Linux worktree of `ducpa1912/vibecut`. Founder's word: "Start B3".

## Where

- Branch `lb/b3-speed` from `ducksuite` `4d250e7` (B2 integrated). Candidate `47d1301`.
- Reservation recorded in operations.md (`0d731c9` on `ducksuite`).
- Not merged. VibeCut `main` untouched.

## What it does

Select a clip, open the Cut focus, and pick a speed from 0.25× to 4× in the new Speed card. The timeline block shrinks or grows and shows a "2×" badge, later clips move, and the preview player plays that clip at its speed with pitch kept. The render matches.

## Model

- `clips[i].overrides.speed`, 1× when unset (setting 1× removes it). One time map: output length = source span ÷ speed (`edits.clip_length`, `timeline-model.js clipDuration`). Split, cut, move, the story end, the preview, generated captions and the leftover check's frame map go through it. Clean ranges stay in source time.
- Render reads the clip's source span exactly as at 1× (same `-ss`/`-t`, same fill call, same fill cache key), then retimes it: `setpts=(PTS-STARTPTS)/speed,fps=target` after the picture filters, `atempo` chained in 0.5–2.0 stages plus `apad` on the sound, `-shortest` as before. A transition beside a sped clip borrows speed × as much source.

## Choices for the founder (picked, reversible)

1. **What moves when you change a clip's speed.** Captions and picture effects (text, images, filters) on that clip scale with it, so they stay on their words and frames. Voice-over, music and sound effects keep their own length and only move to where their first moment now plays; they are not sped up. Alternative: speed up voice and sound that sit on the clip too.
2. **The leftover-text check skips sped clips.** Their frames are no longer one source frame each, so the check's frame match doesn't hold. Their fill still runs exactly as at 1×. Alternative: build a sped frame map for the check (more work, a later step).
3. **Fixed menu of speeds** (0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4) in the card; the API takes any value in range.

## Files changed

`duckcore/edits.py` (`clip_speed`, `clip_length`, `set_clip_speed`, `_retime`; split, cut, move, story end), `duckcore/main.py` (speed route), `duckcore/render.py` (`atempo_chain`, `_speed_video`, `_speed_audio`, `draw()` in output seconds, transition handles in output seconds, per-clip check offsets), `duckcore/captions.py` (generated and appended cues through the speed), `duckcore/inkcheck.py` (frame map), `static/duck/timeline-model.js` (time map), `static/duck/app.js` and `app.css` (Speed card, badge, preview rate, waveform window, sequence player), `tests/test_clip_speed.py` (new, 20 cases). Outside the reservation: `tests/test_clip_scope.py` extends the function list and stubs of its UI test with the new card's functions.

## Checks actually run (Linux, ffmpeg 6.1.1, no footage, no generated video)

| Command | Result |
|---|---|
| `pytest -q tests/test_clip_speed.py` on `4d250e7` | 18 failed, 2 passed (move-caption and fill-span guards hold on the base too) |
| same on the candidate | 20 passed |
| `pytest -q` full suite | 554 passed, 5 skipped, 3 failed (macOS fonts, same on `ducksuite`) |
| `find static -name '*.js' \| xargs -n1 node --check` | OK |
| `git diff --check` | clean |
| `atempo` chain on a generated 440 Hz sine at 0.25× and 4× | peak stays 440 Hz; length 4 s ÷ speed within 1% (0.25× ends 66 ms early, hence `apad`) |

No real `setpts` render ran: agents don't generate video.

## Deferred, Mac only

1. Live: set a founder scene to 2×. Pass: output duration = source span ÷ 2 within one frame, and a known word's caption starts within 0.1 s of the audio onset.
2. Live at 0.25× and 4×: no audio drift or cut-off at the clip's end (`apad` with `-shortest`), concat join plays through.
3. Perf: cold render of the 2× clip vs 1×. Fails if over 1.3×.
4. Preview: the player switches rate at clip boundaries in WKWebView with pitch kept.
5. Full suite on ffmpeg 9.0.2.
6. Founder review of the Speed card and badge; confirm or overturn the three choices.
7. Independent tester pass on `47d1301`, since Claude wrote it.

Known limits: the waveform's quiet-span shading on a sped clip is not rescaled; the render time estimate counts source seconds.

## Next owner

Founder for the Mac checks and the choices. Claude integrates on his word.
