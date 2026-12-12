# B2 integration 02

2026-12-12 · Claude (lane B lead), cloud Linux checkout of `ducpa1912/vibecut`.

## What

- Founder's word "Keep picks, merge B2", 2026-12-12. Both choices in [claude-01](claude-01.md) stand: centred transitions keep the cut's length, and the transition is stored on the clip it leaves (`clips[i].seam`).
- Merged `lb/b2-transitions` at `ff4250a` (code `f823deb`) into `ducksuite` at `ada12c5` with `git merge --no-ff --no-commit`. No conflicts. Merge commit `49fd8f7`.
- VibeCut `main` untouched. The B2 reservation in operations.md is released.
- Outside the reservation: one line in `tests/test_clip_scope.py` adds the Transition card's functions to that test's extracted list.

## Checks actually run on the pending merge (ffmpeg 6.1.1)

| Command | Result |
|---|---|
| `pytest -q` (full suite) | 534 passed, 5 skipped, 3 failed |
| `find static -name '*.js' \| xargs -n1 node --check` | OK |
| `git diff --cached --check` | clean |

The 3 failures need macOS fonts and fail the same way on `ducksuite` here.

## Deferred, not run

1. Live: dissolve two founder scenes. Pass: smooth blend, no hard frame jump, no audio click, same total length. No real `xfade` has run yet.
2. Join: body, seam piece, body play through concat copy with no stall (h264_videotoolbox).
3. Perf: one dissolve vs all cuts. Pass: ≤ 1.5× the all-cut time.
4. Leftover text check near a seam with Clean on: no false hit from blended frames.
5. Full suite on the Mac's ffmpeg 9.0.2.
6. Independent tester pass, since Claude wrote B2. The founder chose to merge without it.

## Next owner

Founder for the Mac checks. Claude next in lane B: B3 on the founder's word, with its own reservation. Swarm 2: N1's gates 2 to 8 on the Mac.
