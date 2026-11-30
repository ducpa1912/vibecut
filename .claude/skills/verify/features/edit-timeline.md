# Edit timeline

The timeline shows clip thumbnails, waveforms and track headers. It supports split at playhead,
blade cuts, reordering, and a preview of quiet spans before removing them.

## Sub-features

- `tl-filmstrip` shows video thumbnails and clip labels.
- `tl-headers` shows V, S, T, audio rows and FX.
- `tl-split` splits at the playhead and selects the right half.
- `tl-blade` enables cutting at a click position with **B** and returns to Select with **V** or **Escape**.
- `tl-reorder` supports dragging clips and Alt+Left/Right on the focused clip.
- `tl-silence` previews quiet spans, supports selecting a subset, and applies or cancels the removal.

## How to get to it (user POV)

Open the Edit screen. The timeline is under the player. The buttons use
`split-at-playhead`, `timeline-tool`, `video-eye` and `quiet-open` as their `data-action` values.

## Driving it with drive.mjs

Preconditions:

- Use an imported scratch project. Poll `api GET /api/projects/<id>/check` until `check.state`
  is `done`. If Check is idle on the Check screen, use `[data-action="start-check"]`. Open Editor
  if the app has not already navigated to Edit. Use the full edit ID from the edit list. Use a
  clip with enough duration for interior cuts and a fixture with quiet audio for silence removal.

- **Filmstrip and headers.** Wait for `.timeline-track.video img.film-tile`. Read
  `.timeline .timeline-labels` for V, S, T, A1 and FX. Save the timeline before mutating it and
  count `[data-action="select-clip"]`.
- **Split.** Click `[data-action="timeline-zoom"][data-dir="0"]` for Fit. Read the clip
  bounds from the edit API. Divide the desired timeline time by the sum of the clip durations
  to get the fraction for `click '#timeline-ruler'`. Click
  `[data-action="split-at-playhead"]`. Check the toast `Clip split.`, one extra clip in the
  edit, and `aria-pressed="true"` on the right half's `select-clip` button.
- **Blade.** Return focus to the timeline, then send `node "$D" key b`. Wait for
  `[data-action="timeline-tool"][data-tool="blade"][aria-pressed="true"]`. Click the centre of
  a specific `[data-action="blade-clip"][data-clip="<index>"]` with room on either side and
  check that the stored clip count goes up by one. Send Escape and verify Select is pressed.
- **Reorder.** With two or more clips, run
  `node "$D" key Alt+ArrowRight '[data-action="select-clip"][data-clip="0"]'`. Compare order
  in `api GET /api/projects/<id>/edits/<edit>`. This exercises the keyboard path.
- **Remove silence.** Click `[data-action="quiet-open"]` and wait for
  `dialog[aria-label="Remove silence"][open]`. Click `.quiet-form button[type="submit"]` and
  read `.quiet-form [role="status"]` until analysis completes. If it reports zero quiet spans,
  record the fixture limitation. Otherwise, wait for `.quiet-list input[type="checkbox"]`.
  Click `.quiet-form [data-action="close-modal"]` and verify the clips are unchanged.
  Reopen, find spans again, and use `click` on the checkboxes by `value` to leave one selected.
  Click `.quiet-form [data-apply]:enabled`. Check the removal toast and the drop in the
  sum of clip durations, allowing for rounding in the displayed seconds.

## Gotchas

Use a fresh scratch edit for destructive steps. A blade click within 0.08 s of either edge is
refused. B and V are ignored inside inputs and in focus modes. Story video beats have no source
filmstrip. Drag reorder needs a separate pointer-gesture check.
