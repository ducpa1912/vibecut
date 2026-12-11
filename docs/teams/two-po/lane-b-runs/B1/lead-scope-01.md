# B1 loudness — lane B lead scope (read-only)

- Session: `ses_d9c14a918ffewIXC6GJgP2HXaH`
- Model: Muse Ember 1.1 Free (`opencode-go/muse-ember-1.1-free`)
- Checkout: `/Users/happynghia/Public/Project/Code/drop_eval/ducksuite-lb-core`, branch `lb/b0-clip-scope`, base `0a5d648d5cc7fe2b205db9652b5418b11afbfd7a` (verified by `read`+`run`)
- Mode: read-only scoping. No source/test/brief edits. Only writes: this file, plus generated tones under `build/two-po/runs/B1-scope/` in the ducksuite checkout.
- Marks: `read` = seen in named file:line. `run` = executed in this session. `guess` = inference/proposal, not verified.

FFmpeg runs performed (`run`, homebrew ffmpeg 9.0.2, dir `build/two-po/runs/B1-scope/`):

1. `-30 dBFS` 1 kHz sine, 3 s, 48 kHz mono (`volume=0.0316228`): pass-1 `loudnorm=I=-14:TP=-1.0:LRA=11:print_format=json` → `input_i=-51.05, input_tp=-48.10, input_lra=0.00, input_thresh=-61.05, target_offset=-0.05`, exit 0.
2. Pass 2 with those measured values + `linear=true`: file 192 kHz out; re-measure → `input_i=-14.05, input_tp=-11.06`. Same with `-ar 48000`: 48 kHz out, re-measure `input_i=-14.05, input_tp=-11.05`.
3. Stereo silence: pass 1 → `input_i=-inf, input_tp=-inf, input_thresh=-70.00, target_offset=inf`, exit 0. Pass 2 fed `measured_I=-inf` → ffmpeg error `Value -inf for parameter 'measured_I' out of range [-99 - 0]`, exit 222, no output file.
4. No-audio MP4: `-af loudnorm … -c:v copy -c:a aac` exits 0 and silently writes a video-only file (ffprobe: `video` only); measure-only with `-vn` fails (`Output file does not contain any stream`).
5. Side finding (`run`): this ffmpeg build auto-probes the resampled WAV as mpegts (`could not find codec parameters`); explicit `-f wav` reads it fine. Tests measuring WAV should pass `-f wav` or measure the MP4/AAC output. Not expected to affect MP4.

---

## 1. Where the finished mix exists — one loudnorm point

`read` — `render_edit` order (`duckcore/render.py:1105`):

1. Per-clip segments rendered/kept (`render.py:1172-1289`), each carrying original audio (`-map 0:a?`, optional) or an `anullsrc` track for media beats (`render.py:1197,1212-1214`).
2. Concat copy to `output` (`render.py:1298-1302`, `-c copy`).
3. Optional `.srt` + caption burn, temp file then `replace(output)` (`render.py:1305-1316`).
4. `_apply_visual_effects` — audio stream-copied (`render.py:1463-1465`), early-return when no effects (`render.py:1394-1396`).
5. `_mix_audio(ffmpeg, output, edit, job_dir, progress)` (`render.py:1322`, def `render.py:1561`).
6. `_mix_sfx_audio(ffmpeg, output, edit, job_dir, progress)` (`render.py:1323`, def `render.py:1492`).
7. Leftover check block (`render.py:1331-1368`).

Mix behaviour by case (`read`):

- **No extra tracks:** `_mix_audio` returns early when no rows and no original audio (`render.py:1566-1567`); when original exists it still re-writes through `.{stem}.mix.mp4` → `replace(output)` (`render.py:1578,1616-1624`) unless muted/solo-empty shortcut returns (`render.py:1599-1601`). `_mix_sfx_audio` returns when no audible SFX items (`render.py:1495-1497`).
- **Music/voice/dub:** `_mix_audio` mixes rows + optionally ducked original (`render.py:1584-1615`), video `-c:v copy`, audio AAC 192k to temp, `replace(output)` (above). Early-return cases above leave the concat-copy file in place.
- **SFX:** `_mix_sfx_audio` runs after `_mix_audio`, mixes SFX over `[0:a]volume=1.0[base]` or an `anullsrc` base (`render.py:1516-1528`), temp `.{stem}.sfx.mp4` → `replace(output)` (`render.py:1529-1538`).

**The one place:** immediately after `render.py:1323` (`_mix_sfx_audio` call), before the check block at `render.py:1331`. Every path converges on the single `output` Path there: no-track edits (early returns leave concat copy), music/voice (`.mix.mp4` replaced), SFX (`.sfx.mp4` replaced), plus caption-burn and visual-effects outputs (both already replaced `output` earlier). Putting loudnorm inside `_mix_audio` would miss SFX added afterwards; inside either mix helper would miss the other helper's early-return path.

Proposed helper signature for the brief: `_apply_loudness(ffmpeg, output, edit, progress=None, cancel_event=None) -> dict | None`, called at that line, result kept in a local and merged into the check report (see §5).

## 2. Leftover check, refill retry, caches — what must happen to loudness

`read` — Leftover check is video-only: `inkcheck.check(...)` on `output` frames (`render.py:1341-1347`, per-clip variant `render.py:1335-1338`). Audio processing does not change its result either way; placement before the check costs one wasted loudnorm pass on a first pass that gets discarded (below), placement after the check block (`render.py:1369+`) cannot enter the same `.check.json` already written at `render.py:1368` without a second write.

`read` — Refill retry: on hits with `_retry`, first-pass `output` is unlinked and `render_edit` recurses with `_widen_edit(edit, …)` (`render.py:1349-1365`). `_widen_edit` returns `{**edit, "clean": clean}` (`render.py:520`), so `cut.loudness` survives automatically. In the recursion, untouched clips reuse their segment files (`_reuse`, `render.py:1183-1186`), then concat + caption burn + effects + both mixes re-run (`render.py:1298-1323`). **Consequence:** loudnorm must re-measure on the new mix in the recursive call — it does, if it sits at §1's point, with no extra code. The brief should forbid caching the loudnorm'd file or the measured values across the retry.

`read` — Caches:

- Fill cache (`projects/<id>/fill/`, `textfill.prepare_span` at `render.py:1227-1247`): video spans only, keyed inside textfill (not read here; no audio). Loudness does not touch it.
- Segment files `.{edit_id}_{index:04d}_{grade}.mp4` (`render.py:224-226`): pre-concat, carry un-mixed audio. Loudness target does **not** belong in this key.
- Whole-render reuse: none. Output name is timestamped (`render.py:1140-1141`); no render-output cache exists in the files read.
- Estimate key (`render.py:757-794`) keys on edit id + `updated`; `save_edit` bumps `updated` (`duckcore/edits.py:781`), so a loudness-only save re-measures the estimate anyway.
- Proof cache key includes the whole `cut` dict (`duckcore/main.py:346-352`): adding `cut.loudness` changes proof keys once — harmless extra miss, no change needed.

**Answer:** target stays out of every cache key, provided loudnorm runs post-concat/post-mix on `output` every render. Brief must state: do not cache the loudnorm temp/output or measured JSON across renders or across the refill recursion.

## 3. Cancel in render.py child processes

`read` — Mechanism:

- `RenderQueue.cancel` sets a per-job `threading.Event` and marks the row `cancelling` (`render.py:1859-1865`); the event is created per claimed job (`render.py:1922-1923`) and passed to `render_edit` (`render.py:1949-1952`).
- Inside `render_edit`, `check_cancel()` raises `RenderCancelled` (`render.py:1125-1127`) — called once per clip, before the segment work (`render.py:1173`). It is also forwarded to `textfill.prepare_span` (`render.py:1239`).
- Every ffmpeg step runs through `_run` = `subprocess.run(command, capture_output=True, text=True, timeout=3600)` (`render.py:64-67`). **No Popen, no polling, no kill.** Cancel during any `_run` (segments `render.py:1222,1285`, concat `1298`, effects `1468`, mixes `1537,1623`) takes effect only after that ffmpeg exits; the queue then sees `event.is_set()` and marks cancelled (`render.py:1953-1957`, `1980-1988`).
- Partial-output safety today: mixes write `.{stem}.mix.mp4` / `.{stem}.sfx.mp4` then `replace(output)` (`render.py:1578,1624`, `1529-1538`), so a killed/crashed mix leaves the prior `output` intact (orphan temp only).

**For both loudnorm passes (`read`+`guess` design):** pass the existing `cancel_event` into the helper; call `check_cancel()` before pass 1 and again before pass 2 (never mid-pass, matching `_run` semantics); write pass 2 to `.{stem}.loudnorm.mp4` and `replace(output)` only on success — same orphan-temp behaviour as the mixes. An in-flight pass runs to completion (seconds for audio-only); making it killable means changing `_run` globally (Popen+poll), which is beyond "final mix and report only" — flagged as open question Q2 for Claude, not assumed.

Also (`read`): pass 1 cannot reuse `_run` as-is — it discards captured output on success (`render.py:65-67`) and the loudnorm JSON arrives on stderr. The helper needs its own capture-and-parse (raise `RenderError` on nonzero exit, same `_clean_message`).

## 4. Loudness already applied by limiter/volume steps

`read` — None in the render path. No `loudnorm`, `alimiter`, `limiter`, `dynaudnorm`, compressor or `ebur128` anywhere in `duckcore/render.py`; the only `loudnorm` in `duckcore/` is STT prep audio, unrelated to export (`duckcore/engine/stt.py:721`, `-16 LUFS` for transcription).

Existing gain steps that shape the mix loudnorm will measure (`read`):

- Original ducked to `volume=0.220` when voice/dub present, else `1.000` (`render.py:1585-1586`).
- Track levels clamped 0–1.5, defaults music 0.25, voice/dub 1.0 (`render.py:1589-1591`); SFX default 0.9, clamp 1.5 (`render.py:1509-1510`); applied via `volume=<level>` in `_audio_fragment` (`render.py:1480`) plus fades (`render.py:1481-1488`).
- `amix=…:normalize=0` in both mixes (`render.py:1526`, `1613`): summed tracks can exceed 0 dBFS before AAC encode. **No limiter anywhere**, so peaks already clip at encode today; loudnorm `TP=-1.0` in pass 2 is the first true-peak ceiling, and it cannot undo upstream sum clipping. Worth one line in the brief so nobody promises otherwise.

## 5. Render report written/shown; cut route drops unknown fields — yes

`read` — Reports on disk, both beside the output MP4 in `projects/<id>/renders/`:

- `.{stem}.check.json` — leftover-check report, written only inside `if check:` at `render.py:1348,1368`. On retry recursion the discarded first pass writes nothing (returns at `render.py:1359-1365` before the write).
- `.{stem}.fill.json` — fill summary, always written at `render.py:1373`; read back only by `_done_message` for the completion message (`render.py:659-678`).

`read` — What the UI actually shows: neither sidecar directly. `RenderQueue._loop` copies five check fields from `.check.json` into DB columns (`render.py:1961-1979`; allowlist `render.py:1896-1901` has no loudness column), and `screenRender()` renders Leftover from those queue fields (`static/duck/app.js:4404-4450`). So "report stores and shows loudness" needs a new queue column (schema ALTER following the pattern at `render.py:1676-1691`, allowlist entry, done-update copy) **or** loudness goes into `.fill.json` and only surfaces in the completion message — not the plan's "report says −21.3 → −14.0 LUFS" screen line. See §6 replacement text (proposes the column; Q1 for Claude).

`read` — Cut route: `PATCH /api/projects/{id}/edits/{edit_id}/cut` (`duckcore/main.py:2309-2327`) → `CutBody` (`duckcore/main.py:115-120`, fields aspect/fit/crop/grade/enhance only, no `model_config`, so Pydantic default = unknown fields ignored) → `edits.set_cut` (`duckcore/edits.py:684-730`), which **rebuilds** `edit["cut"]` from a whitelist (`duckcore/edits.py:726-729`). A `loudness` key sent today is dropped twice: ignored by `CutBody`, and absent from `set_cut`'s rebuilt dict. `main.py` edit is therefore **mandatory, not conditional** as the draft phrases it. Note `saveCut` in JS always sends the full cut (`static/duck/app.js:1942-1946`, spreads `state.edit.cut`), so once the field round-trips, unrelated Cut saves will not wipe it — provided `set_cut` stores it back every call.

## 6. Draft flaws and exact replacement text

### Flaws found

1. **`main.py` framed as conditional — wrong.** Draft line 6: "only if the cut route must accept the field". It must (§5: `main.py:115-120`, `edits.py:726-729`). Left conditional, the developer may ship a UI select whose value is silently dropped.
2. **Silent mix instruction is unimplementable as written.** Draft line 9 says handle measured `-inf`; `run` shows pass 2 with `measured_I=-inf` hard-fails (exit 222, no file). Must skip pass 2 on non-finite `input_i` and say so in the report.
3. **No-audio instruction unspecified.** Draft line 9 "handle" — `run` shows unguarded `-af loudnorm` silently produces a no-audio file, and a `-vn` measure fails outright. Needs an explicit `media.has_audio` gate (`duckcore/media.py:107-115`) before pass 1.
4. **Pass-1/pass-2 ffmpeg shape unspecified.** Missing: pass 1 audio-only (`-vn … -f null -`), JSON parse from stderr (last `{…}` block), capture variant of `_run` (§3), pass-2 measured params by name (`measured_I/TP/LRA/thresh`, `offset=target_offset`, `linear=true`), AAC re-encode with `-c:v copy` **and `-ar 48000`** (`run`: without it loudnorm emits 192 kHz; the mix chain is 48 kHz AAC — `render.py:1620`), temp-file + `replace` pattern.
5. **"Show measured values as they are" is not a spec.** Which numbers: pass-1 `input_i/input_tp` = before; pass-2 JSON `output_i/output_tp` = after (predicted by loudnorm, not re-measured from file). The plan's live check measures the file with `ebur128` (plan lines 140-141). Brief must pin: report after = pass-2 `output_*`; unit/live tests re-measure the file independently. Also "if the true-peak limit keeps the result off target, say so" needs a concrete rule (after ≠ target beyond 0.5 LU → note field), not prose.
6. **Report destination unnamed.** Draft line 8 "render report stores and shows" — no existing UI path reads a sidecar (§5). Needs the queue column (or an explicit Claude decision, Q1) named in the brief, plus allowed-file scope for `RenderQueue` schema/`_update` in `render.py`.
7. **Cancel instruction missing mechanics.** Draft line 9 "cancel during either pass" — current `_run` cannot interrupt a running ffmpeg (§3). Brief must say: check before pass 1 and before pass 2, temp+replace, in-flight pass completes. (Killable passes = Q2.)
8. **Retry/cache consequence unstated.** Nothing forbids caching the loudnorm'd output or measured values; §2 shows the refill recursion re-runs the mix, so re-measurement is required. One sentence in brief prevents a wrong optimisation.
9. **Perf gate from plan dropped.** Plan lines 142-144: fails if loudness adds >1.2× audio length. Draft lines 10-11 have no perf check. Add it.
10. **Test tone imprecise.** "-30 dBFS sine" — `run`: 1 kHz sine at amplitude 0.0316228 measures `input_i=-51.05 LUFS` (K-weighting/gating on a pure tone), still lands `-14.05` after two passes, so the test as conceived works — but brief should pin generator (`lavfi sine=frequency=1000:sample_rate=48000:duration=3`, `volume=0.0316228`), per-target ±0.5 LU, and `-f wav` when measuring WAV intermediates (`run` §5 note). "Off leaves audio identical" (draft line 10): pin helper-level — target null/missing ⇒ no ffmpeg call, `output` untouched (plan line 138 says byte-identical mix).
11. **Progress fractions collide.** Mixes already report 0.985/0.99 (`render.py:1569,1499`); queue clamps to 0.99 (`render.py:1935`). Brief should give loudnorm progress values (0.99 "Measuring loudness" / "Matching loudness") so the bar doesn't regress. Minor.
12. **Validation specifics missing.** "one of null, -14, -16, -23" — pin type: JSON int only; reject bool/float/str/other ints in `set_cut` with `EditError` (route already maps `EditError`→400, `main.py:2324-2325`). Store shape: `{"target_lufs": <int|null>}` always present after `set_cut`; render treats missing `cut.loudness` (old edits) as Off.

### Proposed replacement text for the draft (drop-in)

Replace draft line 6 (allowed files) with:

> You may edit: `duckcore/render.py` (loudnorm helper + call after `_mix_sfx_audio`, loudness report merge, `RenderQueue` loudness columns only), `duckcore/edits.py` (`set_cut` loudness only), `duckcore/main.py` (`CutBody.loudness` + pass-through on the cut route — required, the route drops unknown fields today), `static/duck/app.js` (Render loudness select + one report fact line only), `tests/test_loudness.py` (new).

Replace draft line 8 (Build) with:

> Build: `cut.loudness = {"target_lufs": null | -14 | -16 | -23}` on the edit, stored by `set_cut`, validated there (JSON int or null only; anything else is `EditError`). Missing `cut.loudness` (old edits) reads as Off. Add `_apply_loudness(ffmpeg, output, edit, progress, cancel_event) -> dict | None` in `render.py`, called once immediately after `_mix_sfx_audio` (`render.py:1323`) — the single point every path passes through (no-track early returns, music/voice mix, SFX mix). If target is null: return `None`, run no ffmpeg, leave `output` untouched. If `media.has_audio(output)` is false: return `{"target_lufs": t, "before_lufs": None, "after_lufs": None, "note": "no audio stream"}`, leave `output` untouched. Pass 1 (measure): `ffmpeg -y -vn -i <output> -af loudnorm=I=<t>:TP=-1.0:LRA=11:print_format=json -f null -`, capture stderr (do not reuse `_run`, it discards output), parse the last JSON block. If `input_i` is not finite (silent mix, `-inf`): skip pass 2 — feeding `-inf` as `measured_*` fails in ffmpeg — return `{"target_lufs": t, "before_lufs": None, "after_lufs": None, "note": "silent mix"}`. Pass 2 (apply): same input, `-af loudnorm=I=<t>:TP=-1.0:LRA=11:measured_I=<input_i>:measured_TP=<input_tp>:measured_LRA=<input_lra>:measured_thresh=<input_thresh>:offset=<target_offset>:linear=true`, `-c:v copy -c:a aac -b:a 192k -ar 48000 -movflags +faststart` to `.{stem}.loudnorm.mp4`, then `replace(output)` — video copied, never re-encoded; `-ar 48000` is required or loudnorm emits 192 kHz. Report after = pass-2 JSON `output_i`/`output_tp`. Return `{"target_lufs": t, "before_lufs": <input_i>, "after_lufs": <output_i>, "true_peak_after": <output_tp>}` plus `"note": "true-peak limit: <after> LUFS, target <t>"` when `|after - t| > 0.5`. Check `cancel_event` before pass 1 and before pass 2 (an in-flight pass runs to completion, as with every `_run` step today); never write `output` directly. Re-measure on every render, including the refill recursion — do not cache the measured values or the loudnorm'd file, and do not add the target to any cache key (fill/segment/proof keys are unaffected by design). Merge the result into the check report as `report["loudness"]` before `render.py:1368` writes `.check.json`, and into new nullable `RenderQueue` columns `loudness_before`/`loudness_after` (schema ALTER + `_update` allowlist + done-update copy from the sidecar, following the `check_*` pattern) so the Render screen fact line can show `−21.3 → −14.0 LUFS`. If columns are rejected at review, fall back to `.fill.json` + `_done_message` — decide in checkpoint, do not silently pick.

Replace draft line 9 (Cases) with:

> Cases: no audio stream (skip both passes, file untouched, note in report); silent mix (pass 1 measures `-inf` → skip pass 2, file untouched, note in report); cancel before/between passes (raise `RenderCancelled`, `output` untouched, orphan temp acceptable as with today's mixes). None may produce a broken or missing file.

Replace draft line 10 (Tests) with:

> Tests first, generated audio only (`tests/test_loudness.py`): unit — `set_cut` accepts null/-14/-16/-23, refuses -15, "-14", -14.0, true; old edit dict without `cut.loudness` loads and renders as Off; target null ⇒ helper returns `None` and does not touch the output file. Integration (ffmpeg lavfi, no fixtures): 3 s 1 kHz sine, `volume=0.0316228`, 48 kHz — render helper at each of -14/-16/-23 lands within ±0.5 LU when the output file is re-measured (loudnorm JSON or `ebur128`; pass `-f wav` if measuring a WAV intermediate), true peak ≤ -1.0 dBTP, video stream copy-proven (same codec/resolution/duration, `-c:v copy` in the command is not re-encoded — assert output video stream params unchanged). Silent stereo file and no-audio MP4 both finish with `output` still openable by ffprobe. Run the three gates in draft line 11 plus a perf line: loudnorm wall time on a 30 s tone ≤ 1.2× audio length (plan B1 perf gate).

## Open questions for Claude

- **Q1 (report surface):** new `RenderQueue` columns `loudness_before/after` (my recommendation, matches `check_*` pattern and the plan's screen line) vs `.fill.json` + completion-message only? The draft's allowed-file scope ("final mix and report only") arguably covers the columns, but the schema change should be yours to approve explicitly.
- **Q2 (cancel kill):** accept check-before/between-passes with in-flight pass completing (today's `_run` semantics), or require Popen+poll interruptibility for the two loudnorm passes only? My scope note recommends accepting; a poll loop in the helper is contained either way.
- **Q3 (after-value source):** report pass-2 `output_i` (predicted) as proposed, or spend a third audio-only measurement pass on the final file for a measured-after? Cost is one decode pass; tests re-measure independently regardless.

## Hypotheses checked

- H1 "loudnorm inside `_mix_audio` covers everything" — **refuted** (`read`): SFX mix runs after it (`render.py:1323`), and both mixes have early-return paths.
- H2 "target must join a cache key" — **refuted** (`read`): no whole-mix cache exists; fill/segment/proof keys are pre-mix or already include `cut` (§2).
- H3 "cancel interrupts running ffmpeg today" — **refuted** (`read`): blocking `subprocess.run`, no poll (`render.py:64-67`).
- H4 "draft silent-mix handling works by passing measured values through" — **refuted** (`run`): `-inf` measured values are rejected by ffmpeg.
- H5 "loudnorm pass 2 keeps 48 kHz" — **refuted** (`run`): emits 192 kHz unless `-ar 48000` is set.

No `guess` items remain except the Q1/Q2/Q3 design choices above, which are proposals for Claude, not findings.
