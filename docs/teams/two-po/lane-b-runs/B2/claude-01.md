# B2 transitions · Claude 01

2026-12-12 · Claude (lane B lead), cloud Linux worktree of `ducpa1912/vibecut`. Founder's word: "Start B2".

## Where

- Branch `lb/b2-transitions` from `ducksuite` `3d8ca92` (B1 integrated). Candidate `f823deb`.
- Reservation recorded in operations.md (`ada12c5` on `ducksuite`).
- Not merged. VibeCut `main` untouched.

## What it does

Click a clip, open the Cut focus, pick Dissolve, Dip to black or Wipe and a length (0.1 to 2 s) in the new Transition card. The timeline shows the seam's width across the join. The render blends; the preview still cuts.

## Two choices that differ from the plan (reversible, founder to confirm)

1. **Centred transitions on handles, so the cut keeps its length.** The plan says "total duration shrinks by the overlap" and that captions, Clean and voice "map through the new times". Here the blend borrows half its length of picture past A's end and half before B's start, the way NLEs do it, so nothing on the timeline moves and no caption, Clean, voice, SFX or effect time needs remapping. A clip without enough handle (source start or end, or a beat file's edge) or too short to hold it gets a shorter transition in whole frames, and the done message says "· 1 transition shortened to fit". No handle at all falls back to a cut.
2. **Stored on the clip, not in `edit.seams[i]`.** `clips[i].seam = {kind, seconds}` is the transition out of clip i. It moves with the clip, survives index changes from moves and deletes, and `_slice_clip` keeps it only on the piece that holds the clip's last frame. A seam on the last clip is ignored. `PATCH .../clips/{i}/seam`; kind `cut` removes it.

## Render path

- All-cut edit: identical commands to today (test pins the spans and concat listing).
- With transitions: each clip body is drawn by the same per-clip command, trimmed by its transitions. Each seam draws A's tail span and B's head span (2 × half seconds each, through the same picture, grade, fill and blur path as a body), blends them with `xfade` (fade / fadeblack / wipeleft) and `acrossfade` into one short piece, and concat copy joins body, piece, body. Only seam spans re-encode.
- Audio rate of the piece follows A's tail; a side without audio gets silence.
- Retry refill reuses bodies as before; seam pieces always redraw.

## Files changed

`duckcore/edits.py` (`set_clip_seam`, `_slice_clip`), `duckcore/main.py` (seam route), `duckcore/render.py` (`clip_handles`, `transition_plan`, `_render_seams`, `_join_seam`, `_audio_rate`, the clip loop as `draw()`, done message), `static/duck/app.js` and `app.css` (Transition card, seam marker), `tests/test_transitions.py` (new, 14 cases). Outside the reservation: one line in `tests/test_clip_scope.py` (B0, merged) adding the new card's functions to its extracted list, since that test rebuilds `cutFocus` from named functions.

## Checks actually run (Linux, ffmpeg 6.1.1, no footage, no generated video)

| Command | Result |
|---|---|
| `pytest -q tests/test_transitions.py` on `3d8ca92` | 14 failed |
| same on the candidate | 14 passed |
| `pytest -q` full suite | 534 passed, 5 skipped, 3 failed (macOS fonts, same on `ducksuite`) |
| `node --check static/duck/app.js` | OK |
| `git diff --check` | clean |

The render tests check the planned commands with a fake `_run`. No real `xfade` ran here: agents don't generate video, so the blend itself is unverified until the Mac run.

## Deferred, Mac only

1. Live: dissolve two founder scenes, render, scrub the seam. Pass: a smooth blend, no hard frame jump, no audio click, same total length.
2. Join check: the concat copy of body, seam piece, body plays with no stall or timestamp jump (h264_videotoolbox on the Mac).
3. Perf: same edit with one dissolve vs all cuts. Pass: ≤ 1.5× the all-cut time.
4. Leftover text check near a seam on an edit with Clean: blended frames could raise a false hit.
5. Full suite on ffmpeg 9.0.2.
6. Founder review of the Transition card and the seam marker; confirm or overturn the two choices above.
7. Independent tester pass on `f823deb`, since Claude wrote it.

Known limits: the preview doesn't blend yet; the render time estimate doesn't count seam spans.

## Next owner

Founder for the Mac checks and the two choices. Claude integrates on his word.
