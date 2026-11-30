# Clip or whole cut, the rest of Editroom, and native Swift (REQ-20261201-01)

Founder, 2026-12-01, asked for a plan covering:
- colour wheels;
- a different grade on each clip;
- speed ramps;
- transitions;
- loudness targets on export;
- "Color grading and most of our features should have a toggle button to apply per clip/that
  exact clip or whole video/whole current active cut";
- "the plan to change to native swift";
- "all work will be in lane B for now".

**Lane B** is owned by Codex Astra 6.2: it writes each PR's brief and gives final approval.
Claude, as main PO, owns this plan, the register, integration and Git writes. Nothing here starts
before lane B's preflight passes (`TODO.md` Now: REQ-20261127-01).

## What changes for the creator

- **One scope switch.** Every setting that can differ per clip shows the same two-way switch:
  **This clip** or **Whole cut**. "Whole cut" is today's behaviour: the setting applies to the
  active edit. "This clip" stores an override on the selected clip only. A clip with overrides
  shows a small marker on the timeline, and the switch has a "Back to whole cut" action that
  drops them.
- **Grade per clip.** Each clip can carry its own look, strength and sliders. The player, the
  filmstrip and the render all use that clip's cube.
- **Loudness on export.** Render gets a target: Off, −14 LUFS (YouTube and Spotify), −16 LUFS
  (podcasts) or −23 LUFS (broadcast). The report shows the measured loudness before and after.
- **Transitions.** Between two clips: Cut (the default), Dissolve, Dip to black, or Wipe, with a
  length. They show on the timeline seam and in the preview.
- **Speed.** A clip can run at a constant speed from 0.25× to 4×, and later with a ramp. Its
  audio, captions and Clean ranges follow.
- **Colour wheels.** Shadows, midtones and highlights wheels. The maths is already in the cube
  (G1 kept the wheel terms at zero).
- **Native Swift.** The app moves screen by screen from the web UI in WKWebView to SwiftUI with
  AppKit, behind a flag, ending with the web UI deleted (N1–N8 in `PLAN.md`).

## The data shape (settle once, in PR B0)

Today `edit.cut` holds the output settings (aspect, fit, crop, enhance, grade) for the whole edit.
`edit.clips[i]` holds a clip's range, volume and fades.

```text
edit.cut                      the whole-cut values (unchanged; today's files load as-is)
edit.clips[i].overrides       optional: {grade?, enhance?, framing?, speed?}, only keys set "This clip"
edit.seams[i]                 optional: the transition between clips i and i+1 {kind, seconds}
edit.cut.loudness             optional: {target_lufs | null}
resolve(edit, i, key)         overrides[key] if present, else edit.cut[key]: the only reader
```

Which settings take the switch:

| Setting | This clip | Whole cut | Why |
|---|---|---|---|
| Grade (look, strength, sliders, wheels) | yes | yes | founder request |
| Enhance (sharpen) | yes | yes | depends on the source |
| Framing and crop inside the output | yes | yes | each shot needs its own framing |
| Output aspect and fit | no | yes | one output frame per render |
| Speed | yes (only) | no | speed is a clip property |
| Transition | per seam | "apply to all seams" | a seam sits between two clips |
| Loudness target | no | yes | measured on the final mix |
| Volume and fades | already per clip | add "apply to all clips" | they exist per clip today |
| Captions style, voice, SFX | no | yes | already timed ranges or whole-edit |

Every renderer, preview and filmstrip reads values only through `resolve`. A shared
`scopeSwitch()` in the UI writes either `edit.cut[key]` or `clips[i].overrides[key]`.

## PRs in landing order

All are on lane B, one at a time: lane B has one direct PO, so they can't run in parallel. The
base is the integration SHA the register records at dispatch.

```text
B0 scope model + per-clip grade ──┬─> B1 loudness target (independent of B0's UI; needs only render.py)
                                  ├─> B2 transitions ──> B3 constant speed ──> (native N4 adds ramps)
                                  └─> B4 scope switch for enhance and framing
N0 native decisions (founder) ──> N1 shell ──> N2 Check ──> N3 Edit desk (+ wheels, native only)
                                  ──> N4 timeline (+ speed ramps) ──> N5 Clean ──> N6 Preview ──> N7 Render ──> N8 delete web UI
```

| Id | Change | Depends on | Files it may touch | Review-gated (changes an interaction) |
|---|---|---|---|---|
| B0 | `overrides` + `resolve` and per-clip grade (core, render, preview, filmstrip) + the scope switch on grade | — | `duckcore/edits.py`, `duckcore/grade.py`, `duckcore/render.py`, `duckcore/main.py` (edit and grade routes), `static/duck/app.js` (Cut Focus grade, filmstrip), `static/duck/app.css`, `tests/test_clip_scope.py` | yes |
| B1 | Loudness target on export (two-pass `loudnorm`) | — (it may land before B0) | `duckcore/render.py` (final mix), `duckcore/edits.py` (`cut.loudness`), `static/duck/app.js` (Render target select), `tests/test_loudness.py` | yes (a new Render control) |
| B2 | Transitions on seams (`xfade` and `acrossfade` across segment joins) | B0 | `duckcore/edits.py` (`seams`), `duckcore/render.py` (concat becomes joins), `static/duck/app.js` (seam control and preview), `tests/test_transitions.py` | yes |
| B3 | Constant clip speed (`setpts` and `atempo`; captions, Clean and voice follow) | B2 | `duckcore/edits.py`, `duckcore/render.py`, `duckcore/levels.py`, `static/duck/app.js`, `tests/test_clip_speed.py` | yes |
| B4 | The scope switch on enhance and framing; "apply to all clips" for volume and fades | B0 | `duckcore/edits.py`, `duckcore/render.py`, `static/duck/app.js`, `tests/test_clip_scope.py` | yes |
| N0 | Founder decisions for native: SwiftUI + AppKit, or AppKit only; freeze the web UI; flag cutover | — | `PLAN.md` only | founder call |
| N1–N8 | The native track as written in `PLAN.md`, with two additions: wheels go into **N3** (Cut Focus) and speed ramps into **N4** (timeline curve) | N0, then in order | `mac/DuckSuite/**`, XCUITest targets; the core only through the API | each, yes |

**Why wheels and ramps wait for native.** Both are rich controls: a 2D colour puck, and a curve on
the timeline. Building them in the web UI first means building them twice, because N3 and N4 would
rebuild them. Their core maths lands earlier: wheels already exist in the cube, and ramps reuse B3's
time map. So a native screen only has to draw them.

**What the web UI stops getting.** From N0 on, the web UI only gets what B0–B4 need. Every new
screen work goes native.

---

## B0 · Scope model and per-clip grade

- [ ] Depends on: nothing. Lane B preflight passed (REQ-20261127-01).
- [ ] Files: as listed in the table. Reserve them in the register before dispatch.
- [ ] **Builds:**
  - `clips[i].overrides.grade`, read only through `resolve`;
  - render bakes and caches one cube per distinct grade, and each segment uses its own clip's cube;
  - the preview and the filmstrip ask for the cube of the clip under the playhead or tile;
  - Cut Focus grade gets the This clip / Whole cut switch;
  - a timeline marker on overridden clips;
  - "Back to whole cut".
- [ ] **Result you see:** grade clip 2 Teal and orange on "This clip". Clips 1 and 3 keep the
  whole-cut grade in the player, in the filmstrip and in the render.
- [ ] **Unit:** `resolve` precedence; old edits load unchanged; one cube per distinct grade; the
  render cache key changes only for the overridden clip's segment; "Back to whole cut" removes the
  key.
- [ ] **Live** (project verify skill, its own scratch instance): needs a founder clip
  (`DUCK_VERIFY_MEDIA`).
  - **Scenario:** import, Check, open Edit, set a whole-cut look, set clip 2 to Mono on "This
    clip", render.
  - **Pass:** `ffprobe` and frame stats show clip 2's frames with saturation near 0 and clips 1
    and 3 not, at frames 0.5 s inside each clip. The player screenshot on clip 2 is grey.
  - Without a clip, this box stays **blocked**.
- [ ] **Perf:** render wall time of a 3-clip graded edit. Measure the trunk baseline first with
  one whole-cut grade. **Fails if** the per-clip render is more than 10% slower with one override,
  for the same output.

## B1 · Loudness target on export

- [ ] Depends on: nothing. It may land before B0.
- [ ] **Builds:** `cut.loudness.target_lufs`. The final mix gets a two-pass
  `loudnorm=I=<target>:TP=-1.0:LRA=11`: pass 1 measures, pass 2 applies the measured values. The
  render report shows the integrated loudness before and after.
- [ ] **Result you see:** Render → Loudness: −14 LUFS. The report says "−21.3 → −14.0 LUFS".
- [ ] **Unit:**
  - a tone file generated as signal data (−30 dBFS sine, allowed like P-D's test audio) lands
    within ±0.5 LU of the target;
  - Off leaves the mix byte-identical;
  - true peak stays at or below −1.0 dBTP.
- [ ] **Live:** render the founder clip at −14, then measure the output with
  `ffmpeg -af ebur128`. **Pass:** within ±0.5 LU.
- [ ] **Perf:** render time with the target on, against off. The baseline is the same edit with
  the target off. **Fails if** it adds more than 1.2× the audio length in seconds (the second pass
  is audio only).

## B2 · Transitions on seams

- [ ] Depends on: B0, which gives segments their own grade, so a dissolve blends two graded sides.
- [ ] **Builds:** `edit.seams[i] = {kind: cut|dissolve|dip|wipe, seconds}`.
  - Render replaces plain concat at a non-cut seam with `xfade` on video and `acrossfade` on audio,
    taking the overlap from both clips' handles. A clip without enough handle gets a shorter
    transition and a warning.
  - Total duration shrinks by the overlap.
  - Captions, Clean and voice map through the new times.
- [ ] **Result you see:** click a seam, choose Dissolve, 0.5 s. The preview and the render blend,
  and the timeline seam shows the transition's width.
- [ ] **Unit:** duration math, the handle limit, the caption and Clean time map across a seam,
  and the cut seam keeping today's concat byte path.
- [ ] **Live:** dissolve two founder-clip scenes. **Pass:** frame stats across the seam change
  smoothly; there is no hard frame jump inside the 0.5 s.
- [ ] **Perf:** render time of a 3-seam edit, dissolves against cuts. The baseline is the
  all-cut edit. **Fails if** the dissolves cost more than 1.5× (only the seam spans should
  re-encode).

## B3 · Constant clip speed

- [ ] Depends on: B2, which shares the time-map work.
- [ ] **Builds:** `clips[i].overrides.speed` (0.25–4.0).
  - Video uses `setpts`. Audio uses chained `atempo` with pitch kept.
  - Levels, the waveform, captions, Clean ranges and voice all map through the clip's speed.
  - The fill cache stays in source time, so fill is not re-run.
- [ ] **Result you see:** set clip 2 to 2×. It plays twice as fast with normal pitch, the timeline
  block halves, and captions stay on their words.
- [ ] **Unit:** the time map both ways, the atempo chain for 0.25 and 4.0, the caption mapping,
  and fill keys unchanged.
- [ ] **Live:** set the founder clip's scene to 2×. **Pass:** the output duration equals the
  source span ÷ 2 within one frame, and a known spoken word's caption starts within 0.1 s of the
  audio onset.
- [ ] **Perf:** the cold render of the sped clip against 1×. **Fails if** it's over 1.3×.

## B4 · Scope switch on enhance and framing; "apply to all clips" for audio

- [ ] Depends on: B0.
- [ ] **Builds:**
  - the same switch on enhance (sharpen) and framing or crop;
  - Volume and Fades get "Apply to all clips";
  - aspect stays whole-cut only, and the switch isn't shown there.
- [ ] **Result you see:** sharpen only clip 3, or reframe only clip 1.
- [ ] **Unit:** `resolve` for each key, and that aspect refuses an override.
- [ ] **Live:** on a founder-clip edit, give clip 1 its own framing and render. **Pass:** clip 1's
  frames show the new crop, and the others keep theirs.
- [ ] **Perf:** none beyond B0's: the same per-segment path.

## N0 · Native decisions (founder)

Decided 2026-12-01, founder: "Accept defaults".

- [x] SwiftUI with AppKit bridges.
- [x] The web UI is frozen after B4: from then on it gets fixes only, and new screen work goes native.
- [x] Cutover is screen by screen, behind a flag.
- [x] XCUITest drives its own app instance.

## N1–N8 · Native track

This follows `PLAN.md` "Native UI track (N1–N8)", each loop with its gate, with three additions:
- every native screen is reviewed with **macOS Design Guidelines**, and verified with XCUITest and
  a screenshot at 1024×700, 1280×800 and 1440×900;
- **N3** adds the colour wheels to Cut Focus, using the cube's existing wheel terms;
- **N4** adds speed ramps as a curve on the clip, using B3's time map extended to piecewise speed.

**Live:** the native app on the Mac, driven by XCUITest. A WKWebView screenshot proves nothing
about a native screen. **Perf:** the timeline scrolls at 60 fps at 16× zoom on the 160 s project.
Measure with Instruments' frame rate, against the web UI baseline taken first.

## What stays unproven

- Every footage-dependent live box needs a clip the founder hands over. Agents never generate or
  fetch footage.
- Lane B's OpenCode preflight is not done yet: High effort, the skills (including macOS Design
  Guidelines), and a Swarm child inheriting the lane model. No PR here is dispatched before it
  passes.
- The native track needs N0's four founder decisions.
