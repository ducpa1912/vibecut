# Colour looks and LUTs

The Edit inspector's colour section gives the user a Look menu (eight built-in looks), a strength
setting, sliders for exposure, contrast, saturation, temperature and tint, and an "Import .cube"
button for their own LUT. One colour cube made by the core grades the render, the graded stills,
the player preview and the filmstrip, so what you see is what renders.

## Sub-features

- `grade-looks` lists the eight looks (Warm film, Golden hour, Film print, Teal and orange, Pastel, Bleach bypass, Mono, Cool night).
- `grade-lut-import` imports a user `.cube` file and refuses a malformed one with a plain message.
- `grade-sliders` changes exposure, contrast, saturation, temperature and tint, and the edit stores them.
- `grade-cube` makes the edit's cube: the same cube for the preview, the still and the render.
- `grade-copy-paste` copies a grade and pastes it onto another edit.

## How to get to it (user POV)

- Edit screen → **Cut** inspector tab
  (`[data-action="inspector-tab"][data-tab="cut"]`) → **Look**. It contains `#grade-look`,
  the `data-grade` sliders, and the **Import .cube** file input (`#grade-lut`).
- The Copy grade and Paste grade buttons (`data-action="copy-grade"`, `data-action="paste-grade"`)
  and Reset (`data-action="grade-reset"`).

## Driving it with drive.mjs

Preconditions:

- `doctor` is OK. The looks check needs no footage. Everything on the Edit screen needs an
  imported project from `DUCK_VERIFY_MEDIA`.

- **Looks are offered.** `node "$D" api GET /api/grade/looks` returns the eight names in order, and
  `luts: []` on a fresh root.
- **Pick a look.** Open Edit and select Cut. On a neutral edit, capture `shot grade-before`.
  Wait for `#grade-look:has(option[value="Teal and orange"])` and run
  `node "$D" type '#grade-look' 'Teal and orange'`. Read
  `api GET /api/projects/<id>/edits/<edit>` until `edit.cut.grade.look` is `"Teal and orange"`.
  Once the graded picture is visible, capture `shot grade-after` at the same playhead.
- **Cube follows.** `api GET /api/projects/<id>/edits/<edit>/grade/cube` returns `size: 33`
  and a non-empty `hash`. Choose **None** with `node "$D" type '#grade-look' ''`. Wait for
  `edit.cut.grade.look` to be `null` and expect `size: 0` on the neutral edit.
- **Sliders.** Run `node "$D" type '[data-grade-number="temperature"]' 50` and verify the edit
  stores `edit.cut.grade.temperature: 50`. The cube should return to size 33. Set the value
  back to 0 before comparing an identity LUT.
- **LUT import.** Write `identity.cube` to this run's `fixtures/` directory using the example
  below. Run `node "$D" upload '#grade-lut' identity.cube` and check that
  `api GET /api/grade/looks` lists a new ID under `luts`. Confirm the edit's grade uses that ID
  with strength 100. Repeat with a malformed `.cube` such as a `LUT_1D_SIZE` fixture. Read
  `#toast.is-bad` for the refusal and verify the catalog has no new ID.
- **Evidence.** Keep the before and after screenshots and the selected grade and cube fields.

With the lifecycle helper variable `V` set, create the text fixture for the active run:

```sh
RUN_ID="$("$V" status | python3 -c 'import json, sys; print(json.load(sys.stdin)["RUN_ID"])')"
cat > "build/verify/runs/$RUN_ID/fixtures/identity.cube" <<'CUBE'
LUT_3D_SIZE 2
0 0 0
1 0 0
0 1 0
1 1 0
0 0 1
1 0 1
0 1 1
1 1 1
CUBE
```

## Gotchas

- The first render of a graded edit is cold: the cube hash is part of the render cache key.
- The Mac app picks LUT files with a native dialog. Here the web file input stands in for it, so
  say that in the report.
- Exposure ±100 maps to ±2 stops. Temperature now really warms the picture (grey 128 becomes about
  143,128,112 at +50). That differs from renders made before G1, and that's expected.
