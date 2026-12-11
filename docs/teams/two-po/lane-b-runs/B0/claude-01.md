# B0 Claude review and fix 01

2026-12-11 · Claude (lane B lead), cloud Linux checkout, no access to the founder's Mac.

## Where

- Worktree: cloud clone of `ducpa1912/vibecut`, branch `lb/b0-clip-scope`.
- Candidate reviewed: `0bb7412` "wip(b0): per-clip grading" (founder's push), base `0a5d648`.
- Integration branch `ducksuite` at `e8bb116` was read only. Nothing merged. VibeCut `main` untouched.
- This checkpoint lives on the B0 branch because the B0 folder is not on its base. It lands in `ducksuite` with the B0 merge.

## Review of 0bb7412

Read: edits.py, main.py, render.py, app.js, app.css diffs and tests/test_clip_scope.py, against developer-06, full-suite-tester-03 and PR.md.

- Fix 1 (mixed grades bypassed ink prep): confirmed. Ink is built once in source space for all clips; `test_mixed_grade_preparation_matches_uniform_grade` covers it.
- Fix 2 (grade form kept the previous clip's identity): confirmed. The card is bound to `gradeFormClipIndex`, does not redraw mid-edit, and the LUT import refuses to save if the clips changed. The five node scenarios pass here.
- Data shape matches the plan: `clips[i].overrides.grade`, `edits.resolve` is the only reader, split deep-copies overrides, DELETE drops an empty `overrides`.
- New finding, fixed below (P2): a source-time pick matched inserted beats. Beats keep file times 0..length, so a beat before the source clips took the grade of a source frame in the clean preview route and in `render_frame` without `clip_index`. The web app passes `clip_index` for most calls; the native shell and legacy callers do not.
- Minor, left as is: the playback `timeupdate` handler calls `syncGradeForm()` twice; the clip grade routes, like `PATCH /cut`, do not check `expected_updated`.

## Change made

Commit `f975998`: `edits.clip_index_at_source` is the one source-time picker for the preview route and `render_frame`. It skips beats and keeps the last-clip fallback. `main._clip_index_at` removed. Files: `duckcore/edits.py`, `duckcore/main.py`, `duckcore/render.py`, `tests/test_clip_scope.py` (all inside the B0 reservation).

## Checks actually run (Linux, Python 3 venv with requirements + requirements-dev + onnxruntime)

| Command | Result |
|---|---|
| `pytest -q tests/test_clip_scope.py -k beat` before the fix | 2 failed (bug reproduced) |
| `pytest -q tests/test_clip_scope.py` after | 18 passed |
| `pytest -q` full suite at `0bb7412` | 490 passed, 5 skipped, 3 failed |
| `pytest -q` full suite after the fix | 492 passed, 5 skipped, 3 failed |
| `find static -name '*.js' \| xargs -n1 node --check` | OK |
| `git diff --check` | clean |

The 3 failures are `test_effects.py::test_text_effect_creates_png` and two in `test_text_effect_size.py`: they need macOS fonts under /System/Library/Fonts and fail identically on `ducksuite`. Not run: live render with a founder clip, the perf check, the Mac app.

## Remaining for B0

1. Live check on the Mac with a founder clip via `DUCK_VERIFY_MEDIA`: two clips with different grades render, and the ink check reads each with its own look.
2. Perf: one override costs at most 10% over the whole-cut grade.
3. Founder interaction review of This clip / Whole cut, the timeline marker and Back to whole cut.
4. Full suite on the Mac (fonts) on `f975998`, then Claude integrates with the `--no-ff --no-commit` merge into `ducksuite`.

## Next owner

Founder for items 1 to 3 on his Mac (one heavy job at a time). Claude integrates after that. Next lane B build: B1 loudness (insertion point and silence edge cases in B1/lead-scope-01.md).
